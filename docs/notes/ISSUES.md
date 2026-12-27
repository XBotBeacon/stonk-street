# BrokeStreet — Known Issues

Living list. Add anything noticed but not fixed, so it does not get rediscovered
from scratch later. Format: **severity** · what · where · what we know.

Severity: 🔴 blocks play · 🟠 visible/annoying · 🟡 cosmetic · ⚪ nice-to-have

---

## Open

## 2026-10-07 — TONE: formal and quieter

The owner on the polished title screen: "good so far but could use some
work… too fun, not formal enough, and too loud. Tone them down." Target: a
private bank / trading terminal that is still a polished Roblox game.
Client UI only; edits labelled `-- OCT6 TONE`. Code only, NOT run in Studio
(syntax OK on all six files, tools/howtouse_check ALL PASS). Every public
signature, sub-tab, item art hook and UI_ICONS slot unchanged.

- **Type** (`UI/Theme.luau`): FredokaOne / Luckiest Guy are out of the
  menu, shop and career. `Theme.FACE.DISPLAY` is Builder Sans Bold now
  (same key, so ShopKit / DeskShop / vending pick it up), plus
  `FACE.TONE_X` (ExtraBold: the wordmark), `TONE_B` (Bold: headings,
  buttons, prices, tabs), `TONE_M` / `TONE_R` (Medium / Regular: body),
  `Theme.TONE_MEASURE_FONT` (GothamBold, a touch wider, for GetTextSize).
  Money / counts / the lobby code / the tape stay on RobotoMono.
- **Slabs** (`Theme.slab` / `slabPress` / `inkStroke` / `paintSlab`):
  clamped to an 8 px corner, a 1.5 px hairline in a lighter navy
  (#2C3E6C, not 3 px black), a 2 px shadow at 0.55 alpha, a fainter top
  highlight, hover 1.015 / press 0.985; text strokes capped at 1.5 px and
  softened. New `Theme.slabActive(face, on)`: selected = navy + gold
  hairline (the caller makes the words gold). Gold muted to #E8BE5C/#C4963C.
- **Shell** (`UI/Menu.luau`): wordmark Builder Sans ExtraBold, white STONK
  + gold STREET, 1.5 px stroke, the hard shadow copy hidden; tagline 16/14
  px (was 20/15), grey-blue, letter-spaced. CASH pill: a flat level deep
  green note, value 22 px no outline. Rail: the active item is navy with a
  gold hairline + gold words (no gold slab), icons on rounded squares, grey
  glyphs (gold on PLAY / active). Header: a 3 px gold rule, title with no
  outline, sub line grey-blue; BACK quieter. `card()` / `btn()`: 8 px,
  1.5 px hairlines, a whisper of bevel; "primary" a muted gold fill, "gold"
  a gold hairline + gold text. Picker / leaderboard tab rings are
  hairlines. Shop sticky header: the ticker is a dark tape with muted-gold
  mono; MY WARDROBE and the sub-tab chips use slabActive.
- **TITLE**: the four rules have a gold "01"-"04" mono numeral in a hairline
  square (no gold ball), headings without outline, body grey-blue.
  TODAY (`UI/MenuRetention.luau`): rank = dark chip, gold hairline, gold
  words; the career meter is a slim gold bar; the flame is one flat amber
  drop on a faint square (no yellow heart, no disc). TODAY'S THREE rows are
  level (no tilt, no white rim, no drop): a dark inset with a hairline and
  a thin gold rule; counts in mono; the reward is a small dark chip with
  green text + green hairline (gold "PAID"), not a candy button.
- **Shop cards** (`UI/ShopKit.luau`): tilt clamped to <= 0.8 deg
  (ConfigLate 0.3-0.8), sticker rim a silver-blue (#B0BCD4) 3 px, shadow
  soft and short, the category band 3 px, jewel plates ~20% calmer,
  gentler art-tile bevel, Cash / Robux greens deeper, stamps lean at most
  6 deg (OWNED -5), ribbons level. All `stroke()` asks of 2-3 px draw 1.5
  (4 px panel edges 2), text strokes <= 1.5, px corners 8. Section headers:
  2 px soft drop, hairline, 3 px gold rule, 19 px title without outline,
  sub grey-blue. Tabs: active = lighter navy + gold words + gold hairline
  (no gold-filled segment). Featured card: a 2 px gold line instead of the
  5 px gold frame. Hover 1.02 / press 0.98, shine every 10 s.
- **CAREER** (`UI/MenuCareer.luau`): Builder Sans; badge tilt -0.6 deg,
  soft shadow; rank = navy chip, gold hairline, gold words; progress and
  CLAIM a flat deep green (no candy gradient, no text outline); strip tilt
  x0.4 (<= 0.8 deg), soft short shadows, plates ~20% calmer, the gold ring
  breathes slowly and faintly (0.3 <-> 0.7 over 1.6 s).
- **Config** (ConfigLate, appended): SHOP_B ROTATION 0.3-0.8, HOVER 1.02,
  PRESS 0.98, SHINE_EVERY 10.
- **Measure in Studio** (Client, 1393x841): Builder Sans resolves (no
  invisible text; fallbacks are Gotham); the wordmark width beside CASH
  and the letter-spaced tagline fit; rail labels (LEADERBOARD 19 px in 216)
  in Builder Sans; the shop HOW strips / notes / eyebrows (MED moved from
  condensed Oswald to Builder Sans Medium, so long lines may truncate
  sooner); sub-chip widths (measured with GothamBold); TODAY'S THREE task
  text width beside the smaller reward chip; the rank chip's text height
  (17 px in an 0.18 card-height chip); no text < 14 px; the hairlines
  (1.5 px) read at 841 tall after the canvas UIScale (if they vanish,
  raise Theme.POLISH.STROKE to 2).

## 2026-10-07 — POLISH: one style across the menu

docs/notes/UI_POLISH_2026-10-07.md, in its order. Code only; NOT run in Studio
yet (syntax OK, tools/howtouse_check ALL PASS). Edits are labelled
`-- OCT6 POLISH`. DeskShop and server code untouched.

- **Shared style** (`UI/Theme.luau`, additive): `Theme.slab(gui, fill,
  radius, shadow)` makes any GuiObject a navy (#14214A -> #0E1838) panel
  with a 3 px #05081A outline, 1 px lighter top and a hard 4 px shadow,
  built INSIDE the object (SlabShadow + SlabFace; content goes in the
  face), so it is safe in list/grid layouts. `paintSlab` (navy / gold /
  Color3), `inkStroke`, `slabPress` (calm 1.03 hover / 0.97 press, the face
  sinks onto its shadow), `Theme.FACE.DISPLAY` = FredokaOne.
- **Shell** (`UI/Menu.luau`): wordmark 62 px on TITLE (2.4x the old 26) /
  40 px elsewhere, Luckiest Guy with a 4 px stroke and a hard dark copy as
  shadow, "STONK STREET" with a space, gold tagline 20/15 px; the top bar
  is 128 tall on TITLE, 88 elsewhere (the rail moves with it). CASH is a
  slab pill with a drawn green bill and a 24 px chunky value. The rail is
  six slab buttons (icon disc + FredokaOne 19), the active one gold with
  dark ink, PLAY keeps a gold icon disc; glyph icons until
  `Config.MENU_POLISH.RAIL_ICONS[id]` gets image ids. The section header
  is a slab with a gold tab, title 28 chunky with stroke, white sub, and a
  slab "‹ BACK". `btn()` / `card()` (every PLAY / SOLO / LOBBY / BROWSE /
  LEADERBOARD / SETTINGS control) are chunky now: 3 px dark outline, a
  bevel gradient, FredokaOne; `track()` returns its string unchanged (no
  more letter-spaced caps); MICRO/H1/H2/NAV/BTN use FredokaOne. The
  difficulty picker and leaderboard tabs ring the picked one in gold.
- **TITLE**: the four rules are 2x2 slab cards (gold number disc, chunky
  heading, white body). The TODAY card is three cards in `menu.titleToday`
  (MenuRetention): CAREER mini-badge (rank pill, NEXT: rank, green bar,
  "7 days · $40K to go"; the whole card opens CAREER), STREAK (drawn
  flame, DAY n, TODAY / TOMORROW with grey labels and white values), and
  TODAY'S THREE as three tilted challenge stickers (task, gold bar, n / t,
  a green "+$2K" or gold PAID pill) with a RESETS IN pill. The page scrolls
  only if it has to (narrow stacks it).
- **Cards** (`UI/ShopKit.luau`, same signatures, `set` unchanged): navy
  plate in the soft-white sticker rim; category colour only on a big
  jewel-tone ART tile, a 5 px band and the HOW cap chip (PLATE colours
  ~60-70% saturation, a per-item hue/value nudge so a category is not one
  slab; worn pieces gold, stunts rose). The ▲% pill only on market-ish
  cards (BANK currency or `spec.change`); NEW/HOT/RARE ribbons only via
  `spec.ribbon` or `Config.MENU_POLISH.RIBBONS` (empty: nothing invented).
  No text well; the eyebrow pill is gone where a HOW strip exists and
  shows beside the price only when it fits. The OWNED stamp sits on the
  ART (plus the owner's green tick, Config.UI_ICONS.CHECK); the featured
  card's stamp moved onto its art too, with the GIFT icon on the starter
  deal. Section headers are slabs (no halftone, no gold underline). Cash /
  Robux green a touch calmer. Ticker 50 px/s, shine every 7 s, tilt
  0.6-1.4 deg (ConfigLate).
- **Shop**: a sticky header above the scroll: the ticker, the tab bar
  (PASSES uses the gold ticket icon, UI_ICONS.TAB_PASSES) + a MY WARDROBE
  slab (gold while on), and a sub-tab chip row for the picked tab (WEAR:
  IN YOUR HAND / SUITS / WORN / NAMEPLATE / WRIST / NECK / WAIST / THE
  GROUP; DESK: ON THE DESK / BEHIND YOU / BESIDE THE DESK; PASSES:
  PASSES / THE WARDROBE / LOADOUTS; STUNTS and ALL have none). A chip
  shows one section; a chip hides while its section is empty (wardrobe
  view). The in-scroll banner and wardrobe row are gone (header says THE
  SHOP, the CASH pill is the wallet). JOIN THE GROUP is a real section
  now (kind "group", WEAR tab, members only in MY WARDROBE); its
  remembered order is updated when it is inserted (it went stale before).
  The nameplate panel only shows under ALL / PASSES.
- **CAREER** (`UI/MenuCareer.luau`): the badge photo's light travelled
  toward -Z and lit the character's back; it now comes from over the
  camera (Vector3(-0.35, -0.55, 1)), ambient 232. `MENU_POLISH.BADGE_LIGHT`
  retunes it. Strip plates in the calmer jewel palette; the claimed tick
  uses UI_ICONS.CHECK. "Next" min text 13 (was 12, under the floor).
- **Measure in Studio** (Client, 1393x841): the wordmark (62 px, fits
  beside CASH), rail labels (LEADERBOARD at 19 px in 216 wide), header sub
  lines (truncate), the TITLE page fits without scrolling (rules 188 +
  TODAY 270-300), TODAY'S THREE long task text ("Close a x50 or bigger
  trade in profit") on one line, streak lines, shop cards at 2 columns
  (title / 2-line desc / price 176 px max; SAVE OVER fits on loadouts;
  the Signing Bonus tiles + note), the sub-chip row widths (WEAR has 9),
  that sub-tabs filter and ALL restores, the scroll height under the
  sticky header (92 / 138), the desk shop and vending machine cards with
  the new layout, the career avatar's face brightness, every icon loads.

## 2026-10-07 — OWNER: the desk shop, two finished and four cut

Her answer to "the six switched-off clean items": finish COFFEE and
SECOND_MONITOR, cut the rest. Code only; NOT run in Studio yet (syntax OK,
tools/howtouse_check ALL PASS).

- **Cut** (EXTRA_SLOT, FAST_EXEC, INDICATORS, BIG_STEPS): removed from
  `Config.SHOP_ITEMS` by ConfigLate (`-- OCT6 DESK SHOP`), kept in
  `Config.SHOP_ITEMS_CUT`, still `false` in `SHOP_ITEM_LIVE` (`cut
  2026-10-07`). Shop inventory is per run and never saved, so nothing breaks.
  The desk shop now has six shady + two clean cards.
- **COFFEE** (Terrible Coffee, 4,000 Bank, one use, the proposal's "+25% move
  speed for one day", floor-wide like the Bank): at the next opening bell
  (PREP) one is poured. A mug on every trading desk, every player's
  WalkSpeed x `DESK_PERKS.COFFEE.WALK_MULT` (1.25) until the closing bell,
  banner "TERRIBLE COFFEE ON EVERY DESK", terminal session title
  "COFFEE DAY". Only humanoids at base speed are boosted and only ones at
  exactly the boosted speed are put back (stunts/drills own WalkSpeed too);
  sweeps at 5/15/30 s after the bell catch a late restore. A hand "use" is
  refused (it would spend it for nothing). Bought twice = two days.
- **SECOND_MONITOR** (28,000 Bank, permanent for the run, the proposal's
  rescope): from the next PREP every desk gets a second flat screen beside
  the first, toed in toward the seat. Its glass is a `CRT_Screen` tagged
  `BS_SecondMonitor`, so `client/TerminalUI` draws a live chart on it of the
  asset after the one on the neighbouring desk screen (the four desk screens
  keep their assets). Side picked by a box query + "is it over the desk"
  (left first; right is Wardrobe's desk slot). Banner "A SECOND SCREEN ON
  EVERY DESK", session title "TWO SCREENS". Gone at COLLAPSE / CASHOUT /
  LOBBY / new run.
- Files: `server/Services/DeskPerks.luau` (new, installed into Shop, every
  call pcall-guarded), `Shop.luau` (install + onPhase hook),
  `client/TerminalUI.client.luau` (second-monitor asset, re-scan on removal),
  `client/TradingTerminal.client.luau` (session title from
  `Workspace.BS_DeskPerks`), `UI/DeskShop.luau` (card note from
  `HOW_TO_USE.ITEM`), ConfigLate, new suite `Dev/Tests/DeskShop` (3 tests:
  cut items refused; coffee bought -> next day -> gone at the bell;
  monitor bought -> next day -> still there -> gone at run end).
- **To verify in Studio:** run `DeskShop`; read its log for each monitor's
  side and desk-local position (placement was computed, never seen), check
  nothing overlaps the phone / keyboard / a desk cosmetic, and in the Client
  that the second screen draws a chart and the session card reads COFFEE DAY.

## 2026-10-07 — ITEM ART: real pictures on the cards

Every shop card (menu shop, desk shop, vending machine, money card, group
card, bundle tiles, featured) and every CAREER reward card now shows a real
picture of the item instead of the drawn stand-in. Code only; NOT run in
Studio yet (syntax OK).

- **Sources, first match wins** (client `UI/ItemArt.luau`):
  1. `Config.ITEM_ART[id]` — her uploaded image (empty map, appended in
     ConfigLate; fill it as the 103 images arrive).
  2. Marketplace items (`asset`): `rbxthumb://type=Asset&id=…&w=420&h=420` —
     BLACK_POLO, MONEY_PILE, MONEY_SPREAD (3).
  3. A ViewportFrame photo of the real model, 3/4 camera fitted to the
     visible parts' bounding box, soft light, transparent background (the
     plate colour shows). Models come from `ReplicatedStorage.BS_ItemArt`,
     filled at boot by the new `Services/ItemArt.luau` (Main, guarded):
     Wardrobe props (13) and worn pieces (15; a suit gets a cloth-coloured
     torso block behind its lapels), every Interactables tool template
     (5 cosmetics + the cider), and `Config.ITEM_ART_MODEL` library names
     from PropLibrary / Props_Drinks / SetPieces (13 stunts, 4 Robux rows,
     4 desk-shop items, CAREER_CASH; SetPieces rigs retried for 90 s).
     Inert copies: scripts, sounds, prompts, effects, guis, joints stripped,
     parts anchored. A model that lands after the card was built swaps in.
  4. Otherwise the stand-in, unchanged.
  `Config.ITEM_ART_ALIAS` borrows a picture (PASS_WARDROBE → SUIT_LAME,
  PASS_GOLD_FLEX → MONEY_GUN, BUNDLE_SIGNING_BONUS → SUIT_NAVY,
  BUNDLE_EXECUTIVE → PASS_FLOOR_BOSS, PROD_ROUND → CIDER, BOILER_ROOM →
  BRICK_PHONE). `Config.ITEM_ART_VIEW[id] = { yaw, pitch, zoom }` turns a
  photo whose front is not the model's -Z face.
- **Still stand-ins (14):** CONFETTI_CANNON, PA_ANNOUNCEMENT, GLOW_UP,
  THE_BURN (no single hero prop), PASS_CHANT, PASS_LOADOUT, PASS_DESK_MOVES,
  PROD_BELL, LOADOUT_1..3, PUMP_KIT, SPOOF_BOT, OFFSHORE.
- ShopKit (`-- OCT6 ITEM ART`): `placeholderArt` keeps its signature and
  still returns the "Art" Frame; with a real picture its shapes hide and the
  tile goes transparent; `set` fades the picture (attribute BSDim) on a
  locked card instead of the tile. MenuCareer: the drawn ART stays as the
  fallback; the reward's item picture goes over it; a locked rank dims it.
- Cached per id (the fitted camera + one prepared copy); each card clones it
  once and `set` never rebuilds. ~70 ViewportFrames in the menu shop, built
  with the shop (not lazily per tab).
- **Look in Studio:** the `[ItemArt] N item model(s) published` line and any
  "no model found" warning; the shop by eye — which photos face the wrong
  way or sit too small (fix with ITEM_ART_VIEW), whether a ViewportFrame
  follows the sticker's 1-2 degree tilt (engine limitation if not), the
  suits on their torso block, the ENTOURAGE bodyguard rig, the CAREER strip.

## 2026-10-07 — OWNER: cider for Robux, the stations lend

Her answers to HANDOFF_2026-10-07 "Open" 1 and 2. Code only; NOT run in Studio
yet (syntax OK; howtouse / monetization / inventory / outfits / f2_staging
checks pass).

1. **A ROUND FOR THE FLOOR pours SPARKLING CIDER** (alcohol sold for Robux
   pushes the age rating). Champagne stays a Cash item, unchanged.
   - `Interactables` "8c": tool `CDR_Cider` = the champagne template cloned and
     recoloured (amber Glass body, gold cap/foil, a green apple label band
     `CDR_Label`; textures / SurfaceAppearances / decals stripped), ToolTip and
     BSLabel "Sparkling Cider", BSCosmetic CIDER. CHM_Neck / Spout keep their
     names so the cork and spray work unchanged.
   - `_champagne` pops either bottle (CIDER checks `_owns(plr, "CIDER")`); the
     FX payload carries `tool`; the client sprays from that tool and pours
     apple-gold for cider (`Interact.client` wires `CDR_Cider` too).
   - `_owns("CIDER")` is gift-only (never sold, enforced or not), so the spawn
     kit never hands it out; `giveRound` gifts CIDER (not CHAMPAGNE).
   - ConfigLate `-- OCT6 CIDER / STATIONS`: PROD_ROUND desc says sparkling
     cider. Purchases.luau doc, MONETIZATION_SETUP row 3 (copy + icon idea)
     updated. docs/notes/STORE_PAGE.md and HOW_TO_USE had no champagne wording; the Main
     PA banner ("Everyone on the floor has a bottle.") is unchanged.
   - Test: Purchases "the deliveries" asserts CIDER (template, label, gift,
     `_owns`, carried, desc).
2. **The humidor / ice bucket LEND till the bell** (`Services/Stations`).
   - Anyone takes today's one (PER_DAY), owners too: it goes through
     Inventory with `unique = false`, so an owner's lent one STACKS on their
     own. Full hotbar = HOTBAR FULL, nothing counted.
   - Back at the bell (leaving TRADING) and at the run's end (COLLAPSE /
     LOBBY): `_collectLent` destroys only the lent instance wherever it is
     (hand/backpack top: Inventory steps the next up; a spare under the own
     one: count fixed; the bag: detach, drop it, the rest back via
     giveToBag), plus a sweep of BSBorrowed tools in backpacks / hands.
   - Tooltip from `Config.STATIONS.LENT_TIP`.
   - Tests: LeavingDo stations test now has an owner taking a bottle (stacks
     to 2; after the bell the lent is gone, their own stays, count 1); new
     LeavingDo test: a non-owner's lent cigar, put in the bag, is gone after
     the bell. Hotbar "station with a full hotbar" unchanged and still valid.
   - **To verify in Studio:** run Purchases + LeavingDo + Hotbar; eyeball the
     cider bottle in a hand (the label band size is computed from the mesh's
     extents).

## 2026-10-07 — OWNER: runs won breaks the leaderboard ties

The owner approved §4 Q4: lifetime Cash ties at the cap, so RUNS WON (runs
cashed out = survived to THE LEAVING DO / CASHOUT) is the tiebreak and a column.

- **Count** (Save.luau, `-- OCT6 RUNS WON`): `profile.stats.runsWon`, +1 in
  `Save:awardRun` when `summary.survived == true` (Main sets that only for
  CASHOUT). Dev-tainted runs never count: Main skips the award, and
  `awardRun` now also refuses a summary with `devTainted = true` (no cash, no
  run, no win). History rows carry `won`. Old profiles without the field
  derive it from history (`won` flag, else days >= Config.RUN.DAYS[diff]);
  a lower bound since history keeps 20. `devDropRuns` takes dropped wins off.
- **Encoding** (RetentionRules.packLifetime / unpackLifetime / mergeLifetime):
  `stored = min(lifetimeCash, 9e12) * 1000 + min(runsWon, 999)`; max
  9e15 + 999 < 2^53, well inside int64. The version marker is the STORE: a new
  OrderedDataStore `BrokeStreetLifetime_v2` holds only packed values; v1
  (`BrokeStreetLifetime_v1`) still gets raw Cash (rollback-safe). The lifetime
  page reads both top-10s, prefers a player's v2 row, decodes, sorts cash then
  won; a v1-only player shows `won = nil` ("-"). Never guessed by magnitude.
- **Boards changed**: lifetime only. Solo/Group best-run boards and the weekly
  boards rank DAYS, already tie-broken by the run's bank (packScore), so left
  as they are.
- **Menu**: a `WON` cell in YOUR RECORD (7 cells now) and a `WON n` column on
  lifetime rows (grey label, white value, Scale size 0.1 x 1). Not yet looked
  at in Studio: check "LIFETIME CASH" still fits its 1/7 cell.
- **Tests**: SaveSafety +4 (win counts once / loss + tainted do not; v1 raw +
  v2 packed push; tie order + old v1 read; old-profile derivation), Endings
  snapshot now also asserts runsWon untouched by a tainted ending;
  `tools/retention_check.luau` new lune checks (126 pass in all). Studio suite NOT
  yet run for these.

## 2026-10-06 — SHOP B: the shop in the owner's picked look

Built the round-1 "B" shop (navy grid panel, ticker tape, LED money, tilted
sticker cards, stamps) into `client/UI/ShopKit.luau`, so every shop that uses
it changed at once: the menu SHOP, the DESK SHOP, the first-purchase card
(MoneyCard), the vending machine (MachinePanel) and JOIN THE GROUP
(MenuRetention). Every public ShopKit function kept its signature and its
behaviour (`card` -> (button, set); set(value, state, locked, noteText, cap);
the OWNED / EQUIP / EQUIPPED / SOON / BUY / FLOOR states; HOW strips; MY
WARDROBE; contents tiles; codes / nameplate panel).

- **Cards are stickers**: white 4 px border round a coloured plate (Robux gold,
  SHADY purple, CLEAN blue, suits purple, worn bits pink, hand blue, nameplate
  gold, desk/shelf/floor green), dark outline, hard drop shadow, and a tilt of
  0.8-1.8 degrees that alternates with LayoutOrder (Config.SHOP_B.ROTATION_*).
  Name in FredokaOne with a dark stroke, a ▲/▼ change line in an LED pill
  (a fixed joke figure per item id, the same as on the tape), description +
  note in a dark well, chunky price button with a hard shadow that sinks and
  squashes on press (Cash green, Robux green with a RobuxIcon slot; EQUIPPED is
  the only gold button). Owned: desaturated plate + a tilted green OWNED stamp.
- **Banner** (BANNER_H 74 -> 132): gold ticker tape scrolling the real
  catalogue (Sarpanch if the build has it, else RobotoMono bold), THE SHOP in
  FredokaOne with a 3 px stroke, LED wallet (grey label, glowing green value),
  and a segmented tab bar (`TabSlot`). Menu tabs: ALL / PASSES / WEAR / DESK /
  STUNTS (`ShopKit.MENU_TABS`, `applyTab`). Desk tabs: ALL / SHADY / CLEAN /
  FOR THE FLOOR.
- **Featured hero card** (menu, top of GAMEPASSES): The Signing Bonus, rising
  LED line chart, red STARTER DEAL stamp, Robux button, shine sweep. It shares
  the Signing Bonus card's paint (its `set` is chained in Menu) and visibility.
- CARD_H 156 -> 172, SECTION_H 38 -> 42. Callers use the constants; nothing
  else moved.
- Robux icon: `Config.SHOP_B.ROBUX_ICON` is "" -> a white diamond drawn from
  Frames in the same `RobuxIcon` slot. 🟡 **She owes the real icon.**
- Menu.luau got 5 small edits, all labelled `-- OCT6 SHOP B` (banner kept as
  `shopBanner`; featured block; tab bar block; one `applyTab` line at the end
  of `_applyWardrobeView`; `FindFirstChild("Alt", true)` since Alt sits inside
  the sticker now). MarketStore.luau is the market data store, not a shop: not
  touched.

**Measure in Studio (Client datamodel, window 1393x841):**
1. TextBounds.Y >= 14 on every TextLabel under the shop (nothing is set under
   14 logical; 14 x 1.107 = 15.5). Check TextFits / truncation on: the HOW
   strip `Text` at the narrowest card (min cell 300 wide; 36-char lines), the
   card `Title` (62% of the plate), the featured `Title` at one-column width,
   the price button `Value` for "$1,000,000" sizes, and "ON THE FLOOR" in the
   chip `Cap`.
2. Rotation: every `Sticker` and its `Shadow` share one Rotation; odd
   LayoutOrder negative, even positive, |r| in 0.8..1.8. A top-row sticker's
   corner may poke ~2-5 px past the cell at 3 columns: check the scroller's
   3 px padding does not visibly clip it.
3. Scale, not offset: every GuiObject created by ShopKit inside a card, chip,
   banner, tab bar, LED, featured card and codes panel has Offset 0 in Size and
   Position, EXCEPT hairlines (grid lines, rules, the chart's 3 px line), the
   4/5 px border insets, the 6 px section tab and UIPadding. The OUTER heights
   (CARD_H, BANNER_H, SECTION_H, FEATURED_H) are logical numbers the callers'
   list/grid layouts need.
4. Motion: the ticker `Tape` Position.X.Scale tweens to -(Tape.AbsoluteSize.X/2)
   / Ticker.AbsoluteSize.X; hover sets `Sticker.Pop.Scale` 1.035, press 0.96 and
   the chip `Face` sinks to Y 0.1.
5. DeskShop: tabs hide `Sec_*` frames; FOR THE FLOOR (added later by
   MoneyMoments) obeys the open tab.

**Left:** the menu shop's own panel (Menu's screen frame) is still Menu's
colour; only its banner carries the navy grid. The DeskShop shell's outer
layout (banner wrap, clock, close, log, scroller) is still offset on its
logical canvas as before — its new insides are Scale. No Robux balance can be
read, so the wallet is Cash only. Sounds: cards/tabs/buttons use Sfx.attach
(HOVER / CLICK) — ask her if the shop wants its own buy sound.


## 2026-10-06 — CAREER: the staff badge and the reward strip

**Status: WRITTEN + SYNTAX-CHECKED + `tools/retention_check.luau` (101 pass,
18 new career checks). Studio NOT run. Never published.** The owner's pick
"career option 1" (`docs/mockups/ui_directions.html`, .badge/.track/.rw).

- **CAREER tab** on the menu rail (between SHOP and LEADERBOARD), built by
  `src/client/UI/MenuCareer.luau`, installed from `Menu.new` in a pcall.
  Menu.luau edits are labelled `-- OCT6 CAREER` (NAV, NAV_FOR_SCREEN, TITLES,
  BACK_TO, the narrow rail width `1 / #NAV`, the install block).
- **Staff badge**: white lanyard card, 3 px ink outline, -1.5 deg tilt, hard
  shadow, blue strap into a punched slot. Photo = ViewportFrame clone of the
  character as dressed now (re-shot on every visit to the tab); fallback the
  AvatarBust thumbnail; fallback a drawn stand-in. Display name
  (Names.upperForUser), rank in a gold pill, "Next: X · a of b days · $c of
  $d", green bar = the smaller of the two fractions (both are required).
- **Reward strip**: 7 sticker cards. Claimed = desaturated + green tick +
  "ID ✓"; reached-and-unclaimed or current rank = pulsing gold ring, CLAIM
  when claimable; future = darkened + gold lock. Pictures are drawn
  stand-ins (Frames); swap for real item pictures when they exist.
- **Rewards** `Config.CAREER_REWARDS` (ConfigLate, OCT6 CAREER): Intern The
  Fern, Analyst Navy Pinstripe, Associate $10,000, VP The Watch, Director The
  Desk Bull, MD The Model Yacht, Partner The Supercar + $250,000. Existing
  Cash cosmetics, granted (never equipped); already owned = its shop price
  paid in Cash. Ranks themselves are never sold.
- **Claim**: `profile.careerClaim { rank }` via PartyQuery (RemoteGuard +
  Party throttle) -> `Retention:claimCareer`. `RetentionRules.claimCareer`
  marks `retention.career[rank] = true` before paying (idempotent; survives
  `sanitise`). Players already past several ranks can claim each one.
- **Studio test**: Retention suite, "career rewards: every rank's reward
  exists; a claim pays once, owned items pay Cash".

**Measure in Studio** (Client datamodel, 1393x841): CAREER rail item fits in
the narrow row (six items now); badge AbsoluteSize ~650x245 px and no text
TextBounds overflow (Name, Next line at >= 13 px); every RankName and Reward
label TextBounds inside its box ("The Model Yacht" wraps to two lines);
the ViewportFrame shows the head and chest (camera framing in
`refreshAvatar`); the strap meets the slot. Run the Retention suite.
TODAY card's career line is unchanged (it does not link to the tab yet).

## 2026-10-06 — OWNER: the five new items (arm cast injury, money belt look, wardrobe)

**Status: WRITTEN + SYNTAX-CHECKED + lune checks (`tools/outfits_check.luau`
ALL OK, `tools/howtouse_check.luau` ALL PASS, liquidation / inventory /
retention / monetization checks still pass). Studio NOT run. Never
published.** Ids and wiring: `docs/OUTFITS.md` "OCT6 OWNER: the five new
items". Config: ConfigLate block "OCT6 OWNER: the five new items"
(`Config.OUTFITS.NEW_ITEMS / INJURY / BELT_LOOK`, 3 COSMETICS rows, the
`waist` slot, HOW rows).

**What each item does now**
- **Arm Cast** 112255513946974 (layered Shirt): the fake injury. After a BIG
  or DRAG liquidation, once the player is back up, they wear the cast till
  the bell (`Bodies:_injure`, NpcFactory `ARM_CAST`, through `Pranks.live`:
  restored exactly, off at the bell / run end; a respawn or leave drops it).
  No banner. SMALL / NONE: nothing. R6: skipped quietly. Off switch
  `Config.OUTFITS.INJURY.ENABLED`. Log: `bodies.injuryLog`.
- **Money shorts** 117775991629010 + **Money Stacks Pile** 70444946854077 on
  `NPC_BeltIntern` (THE MONEY BELT), tie shirt kept, bare legs under the
  shorts (`BELT_LOOK.LEGS`). The pile sat on the mummy wrap's hip stack:
  **decision: keep the pile, drop the hip stack** (`_mummify` leaves the
  LowerTorso spot off when a Waist accessory is on; still 10 stacks).
- **Wardrobe** (Cash, owner-only): The Black Polo 3,000 and The Money Spread
  7,000 in THE SUIT slot (worn instead of a suit); The Money Stacks 5,000 in
  a new slot ROUND YOUR WAIST (worn with a suit). New Wardrobe MARKET lane:
  the Accessory is fetched once (description -> throwaway rig; InsertService
  fallback), then worn like every Parts cosmetic. Layered ones skip R6.

**Tests written (Studio, not run)**: Outfits "five new items: ids, the arm
cast costume, the belt intern..." and "wardrobe: the Money Spread, the Black
Polo and the Money Stacks are fetched and worn..." (ARM_CAST is also in
`F6_COSTUMES`, so "costumes: every one of hers on, and back EXACTLY" covers
its restore); Bodies "a BIG liquidation puts the arm cast on till the bell,
restored exactly (a SMALL one does not)"; StuntsFlex money belt test (no hip
stack under the pile); ShopHelp "the Money Spread, the Black Polo and the
Money Stacks: Cash, cheap, in their slots...". Run:
`Outfits | Bodies | StuntsFlex | ShopHelp | Config | Stunts | Passes`.

**Unverified / to look at in Studio**
- 🟠 Whether the Wardrobe's fetch works for these items (description build,
  then lifting the Accessory onto a live player with AddAccessory). If
  `marketState` says failed, the shop still sells them and they are invisible
  (the warn says so).
- 🟡 How the cast reads (which arm, over a suit / jacket at order 12), the
  polo / Money Spread over a player's own avatar clothes and the Parts suit
  lapels (the suit is off when either is worn), the shorts on the slim body.
- 🟡 Equipping a Wardrobe item while a prank costume is on: the costume's
  restore re-adds what was on before it (existing behaviour for every worn
  item); the next profile sync re-dresses.
- ⚪ The shop's section sub-line for `waist` is empty (Menu SLOT_SUB has no
  row; wrist/neck have none either). Client file, not touched.

## 2026-10-06 — OWNER: Verity's pronoun

**Status: WRITTEN + SYNTAX-CHECKED + `lune run tools/outfits_check.luau`
ALL OK. Studio NOT run.** Never published. Edits labelled `OCT6 OWNER` /
`OCT6 VERA PRONOUN`.

**Verity is "he".** Know Your Meme (https://knowyourmeme.com/memes/verity-variants-falsity-minecraft-arg)
calls ThatMob's ARG AI "it" and gives it no gender; the fandom's own meme
("He belongs to backrooms", https://trending.knowyourmeme.com/editorials/guides/what-is-the-veritys-from-minecraft-meme-the-viral-he-belongs-to-backrooms-memes-explained)
says "he". Lovity is the pink, romantic fan variant. So: he/him, as the
owner expected. VERA's own lines are first person (no change needed); the
two Floor Desk bulletins in `shared/Headlines.luau` now say HE / HIS; the
soundboard label (ConfigLate tail); `docs/notes/OPEN_ITEMS.md` item 9 closed.
Code comments and old ISSUES entries still say "she" (not player-facing).

## 2026-10-06 — LEAD: backlog verified in Studio; the owner's §2 decisions

**Imports done (Edit, InsertService):** BatchF3b 130012012804448 (RCN_Raccoon
0.75 x 1.02 x 2.84, TTS_Easel) and BatchOct6F3a 135157710799941
(SWF_Wayfarer) split into PropLibrary. **The owner must File → Save to
Roblox** or they are lost.

**Rojo is live-syncing** in this Studio session: resync reports `changed=[]`
because Rojo already pushed the edits (verified by reading Sources).

**Studio runs:** batch 1 (RemoteFuzz | SaveSafety | Purchases | Retention |
Analytics | Monetization | ShopHelp) 81/85; batch 2 (Hotbar | LeavingDo |
Passes | EventDirector | Bodies | Mechanics | OfficeComedy | Pranks |
Sounds | DevPanel) 93/94. Every failure fixed (all were test bugs except
two real ones):
- 🔴→✅ REAL: RING THE BELL could never be delivered in Studio — the bell
  stand was built only when `PlaceRole.isGame()`, but a Studio server is MENU
  and plays its runs locally. Now built when `isGame() or not canTeleport()`.
- 🔴→✅ REAL: Hotbar stacks never stepped up after `Destroy()` — under
  deferred signals the AncestryChanged handler is disconnected before it runs.
  Inventory also listens to `Destroying` (inventory_check 63/63; fake
  instance got a Destroying signal).
- test bugs: Monetization `noSetPieces and nil or {…}` (the Luau trap);
  RemoteFuzz opened at x2 (not on the ladder); Purchases counted 6 passes.

**The owner's decisions built (Config block `OCT6 OWNER` at ConfigLate's end):**
- Hotbar starts EMPTY: `ENFORCE_COSMETIC_OWNERSHIP = true`. Main also gives a
  newly owned tool at once (diff of owned `kind="tool"` cosmetics on
  `save:onChanged` → `Interactables:giveOwnedTool`). Stations (humidor / ice
  bucket) unchanged pending her answer (Q2). New Hotbar test.
- Small liquidation stays seated: `BODIES.LIQUIDATION.SMALL_SEATED = "slump"`
  → `EmotePoses.LIQ_SLUMP` (client-driven via MechanicsEmotes.play) instead
  of the ragdoll; off-chair is still the limp. **Waist sign unmeasured** —
  look once. New Bodies test.
- Group photo only on a failed run: `SPECTACLE.GROUP_PHOTO.ONLY_ON_FAIL`
  (reads SETTLEMENT's `passed`). Spectacle tests pass `{ passed = false }`;
  new test "a bell that makes the quota takes no group photo".
- Chant hum = her chest-thump clip (`MECHANICS.CHANT.HUM_ID`); the floor
  chant and its players pass `noLoop` so it is not doubled.
- Prices (lane): see MONETIZATION_SETUP §0 — Signing Bonus 49, Exec 179.
- Money gun bars (lane): bar-free note uploaded, decal 89791724285590 →
  image 85610020040595, `MONEY_GUN_NOTE.IMAGE`.
- UI directions + prompt styles mock: `docs/mockups/ui_directions.html`
  (published as an artifact for her to pick A/B and a prompt A–D).

**Her picks (final, 2026-10-06 night):** shop = round-1 "B" (lane SHOP B,
own entry); career = round-2 option 1, the staff badge + reward strip (lane
CAREER, own entry; measured in Studio: all text fits at 1393x841, min 15 px);
prompts = "C" for every prompt → `client/PromptStyle.client.luau` (all 26
office prompts switch to Style Custom; measured via its Studio-only
`Preview` BindableFunction: ring 59 px, key 34 px, action 24 px, radial fill
correct at 40%). The engine fires no PromptShown in an unfocused Studio
window, so a real pop-up was not watched — LOOK once.

**Later fixes this session (Studio-verified):**
- Hotbar stacking (the real cause): under deferred signals every event,
  Destroying included, arrives after the tool is gone, so "was it in the
  hand" was only written at admit time, before the equip. `equip()` now
  records it. Hotbar 9/9.
- THE BURN: the sill (z -50..-48) reached 0.4 into the 2.4-deep clear box at
  every x, so no inside spot was ever clear. `INSIDE_GAP` 1.6 → 2.1.
- NpcFactory: anything a HumanoidDescription silently drops (the money
  shorts: 0 accessories, no error) is fetched with InsertService and added,
  tagged `BSAssetId`. Cast + Outfits green.
- Tests corrected: Cast (classic-only costumes, head-stripping costumes),
  Outfits ambient (startRun goes quiet after TRADING), Memes pumpkin min
  width for MIN_DESK_SCALE.
- LIQ_SLUMP measured on INT_Intern: head 0.51 forward / 0.19 down, hands
  forward — the waist sign is right.
- Quota board labels 10 → ~13 px at 30 studs (0.15 → 0.19 of the height).
- Em dashes out of the menu / MenuController / Alerts player copy.
- Shades on a cube head: fixed in HeadFit (the hinge starts on the outline,
  the contour is sampled at 40/47/55/65 deg): worst 0.107 → 0.060 inside
  (limit 0.08), measured in Edit.
- Shop B measured (menu SHOP, 1393x841): 686 labels, none under 14 px; the
  only overflow was placeholder initials in 22 px contents tiles (now hidden
  under 48 px); cards tilt ±0.8–1.8°; the ticker moves 70 px/s. Robux icon =
  Roblox's built-in `rbxasset://textures/ui/common/robux@3x.png` (white
  hexagon; loads, measured) until she sends art.

**FULL SUITE on the final code (10-06 night): 376 / 378.** The two failures
are the client-driven "while running" probes; re-run alone, the elevator one
passed and a different check failed, i.e. intermittent:
- ✅ was FLAKY: Spectacle "the bell while RUNNING" — after a SEATED photo the
  player was sometimes not back in the chair: `giveBack` made ONE `Sit()` the
  instant the body was unanchored. It now retries for ~1.2 s until seated.
  Spectacle + OfficeDrills then 18/18 and 30/30 (two clean runs).
- 🟡 FLAKY: OfficeDrills "elevator while running" sliding 1.5 s after the
  lift (weight 0); passed on re-run.
- 🟡 FLAKY: Spectacle "the burn" "not at floor height" on the re-run only
  (depends on where the previous test left the player; passed in the full run).

## 2026-10-06 — OWNER: the money gun's black bars, the patrol officer

**Status: WRITTEN + SYNTAX-CHECKED. Studio NOT run.** Never published.
Edits labelled `-- OCT6 OWNER`; Config in ConfigLate under
`-- OCT6 OWNER (officers / money gun)` (`Config.MONEY_GUN_NOTE`, `Config.OFFICERS`).

**The black bars (reasoned from the code and the art, not seen).** The flying
note is a 0.78 x 0.02 x 0.366 Part with the loose-note Decal
(`Textures.Note`, `assets/textures/bill_100.png`) on its Top and Bottom.
- The art carries its title in a SOLID INK BAR (RGB 28,92,54) across the top
  16% plus a 3 px ink border — designed so STATIC props read at six studs. On a
  20–40 px tumbling note the paper lettering in the bar is sub-pixel, so each
  note shows a near-black stripe, on both faces, flipping top/bottom as it
  turns. Darkest on the face pointing down (unlit).
- The Part body was `money_green` (71,115,81): its 0.02-stud edges are dark
  slivers whenever a note is edge-on (the tumble puts many edge-on at once).
- Ruled out: the Gold Flex overlay is off unless the shooter owns the pass, and
  its portrait has a pale background (214,222,196) with a gold ring — nothing
  black; no ViewportFrame; no SurfaceGui Frame with a default background; the
  art has no transparent pixels.
**Fix (client/Interact.client.luau `makeBill`):** the body (edges) is paper
colour (`MONEY_GUN_NOTE.EDGE`); both decals get a brightness lift
(`Decal.Color3` = 1.3, `MONEY_GUN_NOTE.LIFT`); `MONEY_GUN_NOTE.IMAGE` takes a
new bar-free note when it is uploaded. 🟠 **TODO (needs Asset Manager):**
upload `assets/textures/bill_100_air.png` (new, from
`make_textures.py: make_air_bill`; title in ink on paper, no filled bar, tinted
border) as a GROUP image, then set `Config.MONEY_GUN_NOTE.IMAGE =
"rbxassetid://<IMAGE id>"` (the image id, not the decal id). The static cash
props keep `bundle_100.png` / `bill_100.png` unchanged.
**Look in Studio:** fire the money gun (and dev-grant Gold Flex once) in a Play
session. In the Client datamodel, `Workspace.BrokeStreet_LocalFX` → any `BS_Bill`:
Color = 232,242,234; its two Decals' Color3 = 1.3,1.3,1.3; Texture = the
expected id. By eye: no dark stripe on the notes, edge-on notes read pale, the
underside is not black. If a stripe is still there, it is the art's bar: do the
upload above. If the bars appear only with Gold Flex, look at `BS_Faces`
(SurfaceGuis, `Portrait` ImageLabel) and say so. If the lift blows the top
faces out to flat white, lower `LIFT` toward 1.15.

**The patrol officer.** Heat's PATROL (`ArrestStaging:_arriveOne`) now clones
NpcFactory's dressed R15 `ServerStorage.SetPieces.SET_Officer` (her police hat
122897770780809, vest 129735699670242, shirt 16311871726, pants 4944607821)
via the new `ArrestStaging:_patrolTemplate()`. Only a template with
`NpcFactory=true`, `CopHat=true`, `CopVest=true` and RigType R15 counts;
anything else (factory still building at boot, a failed build) falls back to
`COP_Officer` with ONE warning per reason (`[ArrestStaging] patrol falls back
to COP_Officer: …`), recorded in `arrest.patrolRig / patrolRigWhy` and the
clone's `BSOfficerRig` attribute. Walk/idle: Roblox's R15 defaults
507777826 / 507766666 (what SetPieces' R15 visitors, SET_Officer included in
THE CUFFS, already walk on), track speed WalkSpeed / 9
(`Config.OFFICERS.R15_ANIM_SPEED`). An R15 officer stands on HipHeight + half
the root (AnimationConstraint limbs are not posed outside the Workspace, so
the bounding box there lies). **The arrest's officer is unchanged: COP_Officer
(R6).**
**Test:** `Heat` → "the patrol is the dressed R15 officer (hat + vest)" (rig is
SET_Officer, R15, CopHat/CopVest, ≥2 accessories, feet within 1 stud of the
floor, a track playing; then the fallback returns COP_Officer with a reason).
Run `Heat | Cast | Outfits`.
**Look:** at Heat 30–80 the officers out of the lift wear the hat and vest,
walk (legs move, no sliding), stand on the floor, and never sit. The early
patrol in the first ~seconds after boot can still be R6 (the factory has not
published yet) — the log line says so.

## 2026-10-06 — F6: the owner's outfits

**Status: WRITTEN + SYNTAX-CHECKED + lune logic check
(`lune run tools/outfits_check.luau`: ALL OK). Studio NOT run** (the owner is
playtesting). Never published. Studio suite written: `Dev/Tests/Outfits.luau`
(+ Cast and OfficeComedy updated). Every id: `docs/OUTFITS.md`.

Every id was checked on the public APIs (economy v2 asset details, catalog v1
bundle details, thumbnails for the anime items and the heads). Ids live in
`Config.OUTFITS` (end of ConfigLate).

**Wired**
- `SET_Officer` (THE CUFFS, the NOISE COPS pair): her police hat, vest, shirt,
  trousers; copKit drops the Parts cap/badge when they are on. COP_Officer
  untouched.
- `FIR_Firefighter` (FIRE DRILL, THE BURN): the turnout suit; the HeadFit
  helmet stays (the suit has none); Parts bands only without the suit.
- GRR MONDAYS: the photographer is `NPC_TeddyBear` (the catalog Teddy Bear
  body bundle, 3.2 studs, anchored, right arm swung about the shoulder, phone
  in the right hand). Old bear = fallback.
- The hazmat crew (new, no banner, `Services/OfficeOutfits.luau`): yellow +
  red suits with faces; up the lift after GRR MONDAYS' printer (once the bear
  is gone) and, half the time, after THE SNEEZE's desk flip; one mops, one
  meters, both leave. Part of the scene that caused it: no director ask.
- The ambient intern (new, no banner): INT_Worm / INT_Handstand / INT_Frolic /
  INT_Furry cross the floor on the pack's walk and go back down. At most once
  a day (CHANCE 0.4), EventDirector ambient kind `AMBIENT_INTERN`, SOFT.
- Costumes (NpcFactory kinds, through Pranks' stack, restored exactly): DINO,
  CRASH_DUMMY, FAT_CARTOON, KITTEN, SPIDER, SKELETON, BAT_HERO, PYJAMAS,
  GOLD_CAPE. CASUAL FRIDAY's pool = poop undies +
  her costumes. New quiet prank row THE PYJAMAS (`PRANK_PYJAMAS`).
- Capes: THE GLOW UP's gold cape for the stunt, via `Pranks.live`.
- Dev panel: PLAYTEST "9 · OUTFITS", PRANKS · THE OWNER'S OUTFITS, SCENES ·
  THE HAZMAT CREW / JUST THERE.

**Ids that did not match**
- 🟠 110776939170691 (her "bat-hero pants") is "Poop Stained Hearts" — the
  POOP_UNDIES item. Used 11057778886 "Batman Pants" (the shirt's own match).
- 🟡 Teddy, fat cartoon, kitten, spider, skeleton are body-part bundles, not
  suits: wired as body swaps.

**Not wired (HELD, for the lead/owner)**
- Caesars box 114110200543520: the lead's call.

**Not done / known**
- 🟠 The Heat PATROL clones COP_Officer (ArrestStaging `_spawnOfficer`), not
  SET_Officer, so the patrol is still the R6 cop. Dressing it means an R15
  patrol rig + R15 walk ids in ArrestStaging: a lead call.
- 🟡 The SEC agent keeps his suit (a police uniform is the wrong costume).
- ⚪ R6 players get only the rigid costumes (layered suits, body bundles and
  dynamic heads need R15): on an R6 body CASUAL FRIDAY's pick fails quietly
  and that player stays as they are.

**To measure in Studio (Outfits suite + eyes)**
1. All NpcFactory templates build (Cast); SET_Officer has 2 accessories.
2. The pack walks LOAD on an NPC here (Outfits/rigs: Length > 0). If another
   creator's animation is blocked, set `OUTFITS.AMBIENT.ENABLED = false`.
   Also look: does the worm/handstand read on a 2.35-stud intern?
3. The teddy: soles on the floor, arm raise reads, the phone sits in the paw.
4. The mop: handle angle reaches the floor ahead (tilt is a guess); the meter
   in the hand; the hood/visor shows the face.
5. Every costume restores EXACTLY (Outfits/costumes), incl. Wardrobe items.
6. Fire suit + the HeadFit helmet: no clipping at the collar.
7. The police hat over the serious head; the vest over the shirt.

## 2026-10-06 — F1: randomness (GRR MONDAYS, VERA, the openings) and the liquidation beat's rules

**Status: WRITTEN + SYNTAX-CHECKED + lune logic checks. Studio NOT run** (the
owner is playtesting). Never published. Studio tests written (below).

The owner: "I keep getting the same events. VERITY always pops up at the start
of the round. GRR MONDAYS always pops up. Nothing here is really random."

**Root causes (she was right; not stale code, not the RNG)**
- The 2026-10-05 pacing work IS what runs: Main wires the director
  (`svc.director`), every scheduler asks it, the RNGs are `EventDirector.seeded`,
  the Config block "2026-10-05 — PACING" is live. Its shuffle bag and
  rest-after-yesterday memory work across days, but two beats never went
  through any of it:
- **GRR MONDAYS reserved a day-1 slot on EVERY run** (by design: "day 1's
  signature"). A reserved start skips the budget and the pace, so it landed
  25-55 s into every run.
- **VERA greeted every player 15 s into EVERY day** (HELLO on day 1, MORNING
  after) and the greeting is what brings the VERA ball out of the lift with her
  song. Only her tips asked the director (and rested half the days); the
  greeting asked nothing, so she was the first thing of every day.
- Other fixed beats at the start: the desk phone's first ring was always 25-35 s
  in; the morning debrief (THE CHAIN / BIG HEAD) was every morning anybody won
  or lost; and the day's first budgeted event had no pace, so whatever asked
  first landed right at QUIET_START (20 s).
- Measured (EventDirectorSim, 3 servers x 20 runs, day 1's first 90 s): before,
  GRR MONDAYS 18-20 / 20 runs, VERA 20 / 20, the phone 18-20 / 20. After: GRR
  2-3, VERA arrives inside 90 s only when planned for day 1 (≤ 3 / 20), the phone
  6-8 / 20; the most common single thing ≤ 8 / 20 (40 servers: worst 11 / 20),
  11-15 different openings in every 20 runs.

**The fix** (EventDirector rules 11-12; Config block "OCT6 F1" at the end of
ConfigLate)
1. **The run plan** (`D:runPlan()`, rolled at the opening bell of each run's
   day 1): GRR MONDAYS at `RUN_BEATS.GRR_CHANCE` 0.3, never two runs in a row on
   one server (≈ 23% of runs); planned 40-140 s in (was 25-55). The toner
   never lands on last run's victim when anyone else is on the floor.
   VERA is installed on a run at `VERA_CHANCE` 0.5 (0.3 after a run she was in),
   arriving on a run day in `VERA_DAYS` {1, 3} at `VERA_AT` 70-170 s — never the
   first minute. Before her day she does not exist (no greeting, tips or ball).
   Her arrival is an ambient ask (`VERA_ARRIVES`: not in a bad moment; never
   rests), HELLO, and her first tip waits `ARRIVE_LEAD` 25 s. Later days have
   no greeting of their own: MORNING comes with the day's first tip; no tip
   before `MIN_TIP_AT` 60 s. (Across servers / Studio sessions only the chances
   hold — the "not twice running" memory is per server.)
2. **The opening** (rule 12): each day rolls `FIRST_START` 20-75 s; no normal
   or soft start before it ("opening"). Ambient, free, reserved and forced
   starts are not held.
3. Morning debrief: THE CHAIN at `PRANKS.MORNING_CHANCE` 0.5, THE BIG HEAD at
   `BIG_HEAD_CHANCE` 0.4, at a time in `MORNING_WINDOW` 20-80 s (was 4 s → 20 s).
4. The phone's first ring: `DESK_CALLS.FIRST_MIN/MAX` 50-170 s (was 25-35).
5. Dev panel: EVENTS · EVENT DIRECTOR's report now prints "this run: GRR
   MONDAYS yes/no · VERA day N at Ns / not this run · today's first start not
   before Ns".

**Liquidation: the rules as built** (top of Services/Bodies.luau; decided by
`shared/LiquidationRules.decide`, numbers in `Config.BODIES.LIQUIDATION`). Each
real liquidation of a player is exactly one of:
| beat | when | what |
|---|---|---|
| NONE | that player's last beat started < `COOLDOWN` 60 s ago; or a camera beat / staging holds them (THE ELEVATOR with them, THE GROUP PHOTO, THE ASSEMBLE SHOT, an arrest — Main's provider; an anchored root; THE CRAWL; their own beat running) | nothing on the body (LIQUIDATION FACE, the boss fight, the director's cooldown still hear it) |
| SMALL | not BIG | limp on the spot `SMALL_SECONDS` 2.5 s, the oof, back up |
| BIG | lost ≥ `BIG_MIN_LOSS` $500 AND (≥ `BIG_SHARE` 8% of the Bank it came out of OR opened at ≥ `BIG_LEVERAGE` x25) | record scratch, BULLET TIME, limp `BIG_SECONDS` 4 s, back up |
| DRAG | BIG AND (≥ `DRAG_SHARE` 20% of the Bank OR ≥ `DRAG_LEVERAGE` x100) AND their worst liquidation of the day so far AND their first drag today (`DRAG_PER_DAY` 1) | the whole beat: bullet time, ragdoll, two interns, the lift |
- The share is loss / (Bank after + loss). The cooldown memory clears at each
  opening bell. Every beat is still a director bad moment (`liquidating`).
- `Bodies:liquidate(plr, closed)` called directly (dev panel LIQUIDATE ME, the
  Sounds suite) is still the whole beat; `opts.tier` picks another; real closes
  pass `{ rules = true }`. `bodies.liqLog` keeps every decision and its reason.
- Dev panel (PRANKS · BODIES, no new tab): LIQUIDATE ME (SMALL), LIQUIDATE ME
  (BIG, NO DRAG), LIQUIDATION RULES (the numbers + the last decision).
- Main: a new guarded block after the director's gives Bodies the Bank and the
  camera-beat check (`setBankProvider`, `setCameraBusyProvider`).

**Tests written**
- `EventDirector` (+2, and the 4 rule tests now run without the opening unless
  they ask): "run start: 20 runs on one server, nothing in > 60% of the first
  90 s, GRR and VERA only sometimes" (3 servers x 20 runs of 3 days, 1 and 2
  players: no kind in > 60% of runs' first 90 s, ≥ 6 different openings, no
  opening in > 50%, GRR never two runs in a row and only on plan, VERA on
  2-16 of 20, never arriving before 60 s, no tip before her arrival or before
  MIN_TIP_AT, every rule on every start) and "rules: the run plan, forceRun,
  the day's opening" (200 runs: GRR ≈ c/(1+c), never twice running; VERA's
  day/time inside Config; forceRun = the next run only; the opening holds
  normal starts but not ambient/free). Live test also checks `runPlan` and
  VERA's hooks. **Under lune (the suite's own code): 8/8 pass.**
- `Bodies` (+2, 1 changed): the rules table on the live Config; live: x10
  $1,000 = SMALL (limp, up, no bullet time, no interns), a x100 inside the
  cooldown = NONE, x25 after it = BIG (bullet time, limp, up, no interns), a
  camera beat = NONE, Main's providers are wired; the old liquidation test now
  opens x100 and asserts the rules said DRAG.
- `Mechanics` (+1): "vera run": a run without her says nothing at 200 s; a run
  with her at 70 s says nothing at 40 s, HELLO at 71 s, first tip ≥ 95 s.
- `OfficeComedy` (changed): a run forced without GRR plans none on day 1; a run
  with it plans it inside AT_MIN-AT_MAX.
- `Pranks` (changed): the big-head test forces the chances to 1 and the old delay.
- `tools/liquidation_check.luau` (lune, 25 checks incl. a whole day of x100
  liquidations 50 s apart = drag none big none big none): **25/25 pass.**
- EventDirectorSim: GRR / VERA follow the run plan, `Sim.newRig` + `opts.rig`
  (several runs on one director), `Sim.runStarts`.

**Measure in Studio (not run)**: suites `EventDirector | Bodies | Mechanics |
OfficeComedy | Pranks | Sounds | DevPanel`. Then by hand: start 3-4 runs with
the panel closed and read EVENTS · EVENT DIRECTOR at each opening (GRR / VERA
vary; no VERA greeting at 15 s); LIQUIDATE ME (SMALL) / (BIG, NO DRAG) look
right; a real x10 liquidation at the desk is a short flop and stand-up (the
chair: SLIDE_PUSH still shoves them out of it — say if a small one should stay
seated); a real x100 is the full drag once a day.

**Left / not done**: THE GROUP PHOTO still happens at every real bell (an
every-day beat at the END of the day, lane D2/F2's file and test; not touched
while F2 edits Spectacle — say if it should be a chance too). The phone is now
the most common thing of a day's first 90 s (it is one mechanic, every day).
The across-session memory (never GRR two runs running) is per server only;
a profile flag would carry it across servers.

## 2026-10-06 — F2: camera and staging (photo flash, assemble in the bull, the elevator, THE BURN inside, the money pile's load, SPOOKY SEASON)

**Status: WRITTEN + SYNTAX-CHECKED + `lune run tools/f2_staging_check.luau`
41/41 (the pure rules + the Config numbers). Studio NOT RUN** (the owner was
playtesting). Nothing published. Edits labelled `-- OCT6 F2`. Config: the
`OCT6 F2` block at the end of ConfigLate. New pure module
`shared/StagingRules.luau`.

| her note | cause (found in code) | fix |
|---|---|---|
| GROUP PHOTO: "a navy circle whooshes in and out before the flash" | `Spectacle.client` started the shot at the server's lens CFrame, which is 0.4 in front of the camcorder's pivot — INSIDE the Blender camcorder's lens barrel + hood (they reach 0.88 in front, `batch13.py`) — and pushed 0.8 out of it. The dark barrel ring filled the screen and slid off: the "navy circle". | The shot runs from `GROUP_PHOTO.LENS_CLEAR` (1.3) to +`PUSH` (0.6) in front of the pivot (packet carries both); the first frame is already the clear one; the tripod/camcorder are hidden on that screen for the shot (`LocalTransparencyModifier`, restored on release). The flash is a clean white: full white at once, 0.06 s, out over `FLASH_FADE` 0.55. |
| ASSEMBLE: "puts the camera inside the bull" | The orbit centre IS the bull. B7's `clearOrbit` cast from the centre — from inside the statue; a cast never reports the part it starts in, so it slid out through the bull and hit another piece of it (horn / plinth / tail), and the lens was pulled in to just inside that hit: inside the bull. | `ShotFraming.clearOrbitFrom` casts from the RING the people stand on (outside the statue) to the lens; `clearanceAround` + `StagingRules.bestSweepStart` start the 220° sweep on the open side (best worst-case clearance, 24 samples); a pulled-in lens rises up to `ASSEMBLE.MAX_LIFT` 3.5 (`StagingRules.orbitLift`), eased. |
| ELEVATOR: the boss takes far too long | Boss out of the lift (1.1 s) → walk across the floor at 8 → 1.4 s standing → walk back at 8 → 0.9 s at the doors: 10–20 s. | He APPEARS beside you (`_bossSpot`: a clear floor spot 2.2–4 studs away, lift side first, with a planned route to the lift), stands `APPEAR_PAUSE` 0.5, walks you at 16..24 studs/s to fit `WALK_BUDGET` 2.4 s (`StagingRules.elevatorPace`; longer walks are cut by the fade, both put at the doors under the black), `DOOR_BEAT` 0.45 (the fade). Worst case 3.55 s (+0.2 s walk polling) appear → black. The ride is unchanged. Your walk animation speeds up with him. |
| THE BURN: keep the player inside | The stunt stood you on the balcony outside the glass. | You stand INSIDE at the window (`INSIDE_GAP` 1.6 in from the glass's inner face z -48.8), at the first clear spot along the glass nearest you (`_burnSpotClear`: no map part in a 2.4×5×2.4 box; `StagingRules.nearestOrder`), facing out. The pile and fire are on the balcony 3 studs outside the glass in front of you; the aerial ladder's bucket rises beside the balcony AT the glass (toward the middle of the building), and the firefighter looks IN at you, turns to the pile to spray, and looks back in when it is out. Fire dept, foam, lasers, banner, timings unchanged. Store copy now "outside your window". |
| MONEY PILE: "a green translucent box" | `PIL_Load` was a Glass part at 0.15 transparency, (110,150,112) green, standing in for the cash on the pallet. | `PIL_Load` is an invisible carrier; the load is real `PIL_LoadBrick`s (the heap's own CSK_CashStack brick, scaled to sit 2×2 on the pallet, up to 4×5 = 20, `StagingRules.loadLayout`) riding the carriage; during the dump they come off the top one by one and each heap brick flies from the one just removed, tumbling, landing exactly on its slot. |
| SPOOKY SEASON "appears not to be working" | Not the Fortune wiring (row id → `FORTUNE_SPOOKY_SEASON` lands correctly; the PLAYTEST row calls `spookySeason()` directly). It READ as nothing: (1) the traders' desks are full, so pumpkins were skipped or shrunk to 0.65 (0.85 studs among monitors); (2) the ghost was the 2.35-stud INT_Intern under a 2.5-stud sheet, from the lift at 7 studs/s, stood straight behind you (out of your camera); (3) the wash was faint. And one real bug: an error in the ghost task left `spookyRec` "running", so every later SPOOKY SEASON that day was refused ("Refused: one is already out"). | Pumpkins: desk at 1.0, then 0.8 (`MIN_DESK_SCALE`), else full-size ×1.3 on the FLOOR beside that desk (`_spookyFloorSpot`: desk ends / front, clear box, real floor, apart from each other). Ghost: an adult body (`GHOST_TEMPLATES` NPC_Courier → NPC_Plumber → INT_Intern) at 12 studs/s, stands 2.2 behind and 1 to the side. Wash deeper (tint 255,196,140, brightness -0.1, contrast 0.14). The pumpkins and the ghost run under pcall: an error marks the record gone (and despawns the ghost); a failsafe frees it `SECONDS + 30` after. |

Tests written (Studio NOT run):
- `Dev/Tests/Spectacle`: burn test rewritten (you inside the glass, facing out,
  pile outside, nothing in you, bucket at the glass, firefighter looks in /
  back in after); burn-bell test (inside); framing test uses the new push;
  NEW "the group photo (OCT6 F2): the camera's whole push is outside the
  camcorder and tripod" (logs whether the OLD start was inside — the cause);
  NEW "the assemble shot (OCT6 F2): … never puts the lens inside the bull or
  anything" (real map, 1/4/8 people, real-geometry GetPartsInPart, logs the
  old cast's count in the bull); NEW "the money pile (OCT6 F2): real cash
  bricks ride in on the forks … no placeholder box".
- `Dev/Tests/OfficeDrills`: NEW "elevator (OCT6 F2): the boss appears beside
  you; the doors close within 4 s, near or far" (where you are, and a node
  ≥ 55 studs from the lift).
- `Dev/Tests/Memes`: spooky test now accepts floor pumpkins (on the floor,
  ≥ 0.95 wide, no overlaps, ≥ min(6, desks, 4)) and asserts the ghost ≥ 4.5
  tall; NEW "spooky season (OCT6 F2): a ghost that errors does not block the
  next one".
- `tools/f2_staging_check.luau` (lune, 41 checks, run: all good).

To measure in Studio (suites `Spectacle`, `OfficeDrills`, `Memes`):
- 🟡 Photo: the old-start log line should name the camcorder (confirms the
  cause); the new push 0 hits. Then LOOK once: no ring before the flash.
- 🟡 Assemble: 0 lens spots in the bull / map for 1/4/8; the log's "old cast"
  count should be > 0 (confirms the cause). The render step itself (RenderStepped)
  cannot be measured through the MCP — watch it once.
- 🟡 Elevator: doors (black) ≤ 4 s after he appears, near and far; that he
  never appears inside a desk/chair; that the quick leash walk does not look
  like sliding (anim speed scales with him).
- 🟡 THE BURN: the inside spot is clear at the window along the whole south
  wall (desks against the glass?); the fire reads through the glass (glass
  transparency 0.9); the firefighter's face is visible from inside; CameraBounds
  keeps your camera behind you inside.
- 🟡 Money pile: the load bricks sit flat on the pallet (the CSK brick's
  baked mesh rotation is carried by the template's relative CFrames); no
  pop between the scaled load brick and the full-size heap brick.
- 🟡 Spooky: how many pumpkins land on the floor vs desks; `NPC_Courier` is in
  ServerStorage.SetPieces (else NPC_Plumber); the ghost reads at 5–6 studs.

Blender TODO: none new (the load reuses CSK_CashStack).


## 2026-10-06 — F3a: stunt looks (GLOW UP shades + fan intern, THE SNAP's face, THE PUMP, THE MONEY BELT)

**Status: WRITTEN + SYNTAX-CHECKED (lune). Studio NOT RUN** (the owner was
playtesting). Nothing published. Edits labelled `OCT6 F3a`. Her screenshots
10, 11, 13.

1. **THE GLOW UP shades** (image 10, "too circular — more mog") —
   `shared/HeadFit.shades` is now an angular wayfarer: dark trapezoid lenses
   (block + WedgePart `GLW_LensTip`: straight wide top, outer side running in
   0.2 of the lens by the bottom), a THICK glossy black frame (rim 0.12 x the
   lens, min 0.05; the brow 1.6x that, swept up at the outer corner), a thick
   straight bridge, thick black arms round the measured head, gold only as
   trim (a hinge stud and a thin line along each brow). Same fitting as W4/B8
   (measured width, in front of the face, MAX_PROUD clamp). The round
   SHD_Rim / SHD_Bridge meshes are no longer used. The fan intern walks
   backwards 5.6 studs out (was 3.4): `GLOW_UP.FAN_AHEAD` in ConfigLate.
   **Blender:** `assets/blender/props/batch_oct6_f3a.py` → `SWF_Wayfarer`
   (SWF_RimR/L, SWF_LensR/L, SWF_Bridge), bundled to
   `assets/export/BatchOct6F3a/`, **uploaded: asset 135157710799941**;
   `import_props.luau` has `SWF_` + the import name. **NOT imported** (Studio
   was busy). HeadFit fits each piece to the box of the Parts it skins and
   hides those Parts; until the import the Parts version shows. Preview:
   `assets/preview/SWF_Wayfarer.png`. PropColors has no SWF_ rows (HeadFit
   sets the colours itself).
2. **THE SNAP over her face** — the suits' LAYERED jackets wrap over whatever
   layered things the avatar wears (her fur goes over the head), so the
   jacket was stretched over her face. The snap is now classic shirts and
   trousers only (`SNAP.LAYERED = false`; true brings the jackets back); the
   GREY suit gets classic trousers (`classicPants`) instead of its layered
   ones. Head, face and head accessories were never in the swap; the test now
   asserts it per suit. The gold ending is unchanged (she likes it).
3. **THE PUMP** — (a) arms: `ARM_GAIN` 1.25 / `ARM_MAX` 3.0 (were 0.85 / 2.3),
   and an arm already as thick as it is long grows up to 1.6x more; (b) a
   bicep kit you can see on any avatar: an arm-coloured ball (`PMP_Bicep`)
   out past each upper arm's front, growing with the stock, three neon veins
   (`PMP_Vein`) and a red PointLight that throb at the top of every rep
   (`PULSE` 0.1 of the arm), hidden again at the dump; (c) a real push-up:
   the body dips `PUSHUP_DIP` 14 degrees and comes back, the elbows bend
   (two-bone IK, R15 Motor6D elbows; R6 keeps the old rock) to keep the hands
   on the floor; the gym bro does the same in counter-phase; elbows restored
   with the shoulders everywhere. (d) the board (image 11): "PUMP AND DUMP"
   kicker (gold), $TICKER + price (white), "BEACON'S STOCK · BACKED BY
   BICEPS" (white) — and on the owner's own screen "YOUR STOCK · $BEACON"
   (client/StuntsFlex swaps it from the label's PMP_Owner / PMP_Yours
   attributes). "NOT A REAL TICKER" is gone.
4. **THE MONEY BELT** (image 13) — new NpcFactory cast row `NPC_BeltIntern`:
   the woman head + WOMAN_BODY (slim), the interns' tie shirt, trousers,
   full height (the 2.35-stud big-headed intern made the cash read as round
   his face). `MONEY_BELT.RIG`; INT_Intern if she is not built. And a guard
   in `_mummify`: any spot whose stack would reach above the bottom of the
   head (torso frame) is dropped — chest, back, hips, thighs, upper arms only.

**Tests written (not run):** StuntsFlex — snap: no layered clothes in any
suit, head + face ids unchanged, head visible; belt: carrier is
NPC_BeltIntern with NpcHead "woman", highest stack/strap below the neck;
pump: kicker / owner line / attributes / white / no "NOT A REAL TICKER",
push-up dip > 60% of PUSHUP_DIP, elbow bend > 25 deg, hand -0.4..0.5 off
the floor through a rep, bicep visible and > 0.1 out of the arm, neon veins,
a throb. Memes — the shades on 4 stand-in heads: style wayfarer, lens wider
than tall (x1.3), rim >= 0.05, two GLW_LensTip wedges, no round pieces,
black frame bars (plus the old W4/B8 fit checks).

**To measure in Studio (when the lead frees it):**
- import asset 135157710799941 (3D import + import_props), then run World,
  Memes (glow up + shades), StuntsFlex, Cast (NPC_BeltIntern builds; the
  Cast suite has no EXPECT row for her yet).
- the ELBOW SIGN: Angles(+beta) on RightElbow/LeftElbow C0 must bend the
  forearm toward the head in the plank (the IK math is checked in lune:
  hand exactly under the shoulder; the joint sign is not). If the hand test
  fails with the hand high, flip the sign in `poseElbows`.
- the shades mesh orientation after import (Open Cloud uploads: no baked
  rotation, X mirrored — RimR/RimL may come in swapped; swap the names in
  HeadFit's `"SWF_Rim" .. side` if the slant is on the nose side).
- the bicep ball and veins on her avatar (arm colour vs her fur / sleeves),
  the fan intern at 5.6 studs still inside the office, the board text at
  15 px rows (TextScaled; long DisplayNames shrink the owner line).
- whether her fur is itself a layered Jacket/Sweater (then the snap takes
  it off for the stunt and the bell puts it back).

## 2026-10-06 — F4: a custom 3-slot hotbar (stacking, HOTBAR FULL, one inventory API)

**Status: WRITTEN + SYNTAX-CHECKED (lune) + `lune run tools/inventory_check.luau`
63/63 (the server logic over a fake instance tree). Studio NOT RUN** (the owner
was playtesting). Nothing published. Edits labelled `-- OCT6 F4`.

- NEW `Services/Inventory.luau` — the ONE server API every Tool goes through:
  `give(plr, tool, {unique, equip, quiet, overflow="bag"})`, `has/count/canTake/
  remove/detach/stash/unstash/giveToBag/snapshot/toast`. 3 DISTINCT things; the
  same thing STACKS in one slot (top Tool in the Backpack with `BSStackCount`,
  the rest wait in ServerStorage.BS_Inventory; when the top is eaten/thrown/
  taken back the next steps into the same slot, into the hand if it was held).
  A 4th is refused with "HOTBAR FULL / Three things. You have two hands." Paid
  or gifted things (a Robux snack, A ROUND FOR THE FLOOR, the GOLD FLEX gun)
  never vanish: full hotbar → THE BAG, same toast "It went in the bag."
  Stray Tools that skip the API are admitted the same way a frame later.
  Starts itself on first require; creates `Remotes.HotbarEvent` (RemoteGuard.wrap,
  typed: act ∈ hello/stash/take, key ≤ 64 chars).
- Routed through it: the spawn kit (`_giveTools`), hoop take + ball pickup (ball
  stays on the floor when full), the snack, A ROUND FOR THE FLOOR, `lend` on/off
  (GOLD FLEX; off also clears the bag), the stations (full: refused, today's one
  NOT used up; yours in the bag: out of the bag into the hand). `makeTool` sets
  `BSLabel` (the slot name).
- **Design call (her five free toys vs three slots):** ownership is not enforced,
  so everyone owns 5 tools. The spawn kit puts `Config.HOTBAR.SPAWN_FILL = 2`
  in the hotbar (KIT_ORDER: money gun, champagne, then cigar, cheque, brick
  phone into the bag, quietly), so one slot is always free for what you pick up.
  The bag survives respawns; hotbar stacks die with the body like Roblox's.
- NEW `client/Hotbar.client.luau` — 3 slots + a BAG pill, bottom centre, navy +
  gold, Scale (RelativeYY of the screen height; bigger on touch so a slot is
  ≥ 48 real px; clamped to 96 % width; respects the bottom safe inset). Each slot:
  key number, a ViewportFrame picture of the tool's parts, the name, `x3`. The
  held slot is gold-filled. Keys 1–3, B = bag, Backspace = put the held stack
  away; tap on touch; pad D-pad down = next slot (then empty hands), D-pad left =
  bag, B closes it (InputHints ACTIONS HOTBAR_NEXT / HOTBAR_BAG / HOTBAR_PUTAWAY).
  CoreGui Backpack off (and re-asserted every 2 s; MenuController no longer turns
  it back on). Hidden in the menu, the tutorial and a dev preview.
- Tests: NEW suite `Hotbar` (8). `LeavingDo` stations test now also takes the
  cigar out of the bag (the spawn kit puts it there).

### ⚪ Open (F4) — measure in Studio
- 🟠 Run suites `Hotbar`, `LeavingDo`, `Purchases`, `Passes` (the givers changed).
- 🟠 Measure: bar AbsoluteSize/Position at 1393x841 (expect ~568x64 logical, 14 px
  off the bottom); label TextBounds fit for "THE OVERSIZED CHEQUE" and "FLEX MONEY
  GUN" (TextScaled, min 12); nothing else of the HUD sits under the bar (bottom
  centre); toast and bag panel above it; touch emulator slot height ≥ 48 px.
- 🟡 The ViewportFrame icons: does each tool frame sensibly (the cheque's
  SurfaceGui text will not render in a viewport)? Blender TODO: proper icons.
- 🟡 Pad: D-pad left opens the bag only when not seated (the chair spin wins
  while seated, by design). Check D-pad down does not fight GUI navigation.
- ⚪ Buying a Cash money gun still only arrives on the next spawn (pre-existing).

## 2026-10-06 — F3b: world looks (flipchart page, cash counter display, quota board, the raccoon)

**Status: WRITTEN + SYNTAX-CHECKED (lune). Studio NOT RUN** (the owner was
playtesting). Blender batch F3b built, bundled and UPLOADED (asset
**130012012804448**, `assets/export/BatchF3b/_BrokeStreet_BatchF3b.fbx`,
`assets/uploaded.json`) but **NOT IMPORTED** — that needs Studio. Every edit
is labelled `-- OCT6 F3b`. New suite: `hook:Invoke("tests", "start", "WorldLooks")`.

- **THINGS TO SAY flipchart (12.png, bottom half grey)** — cause found: the
  batch-12 easel (`batch12.py easel()`) rotated the backing board, clamp,
  knobs and used pages by Rx(-6 deg), which in Blender tips them BACK, while
  the legs and the Parts pad lean forward. The dark board crossed the page
  ~0.3 below its centre and covered everything under it (exactly where line 2
  was cut). Fixed twice: (1) `SetPiecesMemes buildChart` turns the mesh
  board's / pages' thin axis onto the pad normal and seats the board just
  behind the pad (works on the mesh in the place NOW, a no-op once the fixed
  one is in); the page's SurfaceGui root is an opaque paper Frame (246,244,236),
  unlit, edge to edge. (2) `assets/blender/props/batch_f3b.py` rebuilds
  TTS_Easel with Rx(+tilt) (knobs R90+tilt) and the used pages moved behind
  the board (they overlapped it).
- **Cash counter (14.png)** — the floating 7 x 2.4 BillboardGui is gone.
  `Interact.client buildCounter` now builds a customer display ON the machine
  (local Parts, `BrokeStreet_LocalFX/BS_CounterBoard`): a 2.7 x 1.05 navy
  screen on a chrome stem out of the display housing, 0.3 over the machine's
  top, facing the way the machine's own screen faces, tipped 8 deg down,
  SurfaceGuis front AND back (PPS 100): gold COUNTED TODAY, gold rule, white
  GothamBlack count, gold keyline. Follows the body if it moves. The machine's
  small green LED readout is unchanged.
- **Quota board** — redesigned in `WallDisplays.client buildQuota`: navy
  (14,24,44) with a gold keyline; header `DAY 3 OF 7` (white, GothamBlack)
  left and `$32,500 TO GO` / green `QUOTA MET` right; gold rule; two columns,
  gold labels QUOTA / BANK over big white values (bank goes green when met);
  a rounded gold progress bar (green when met). The market regime ("SELL OFF")
  is off this board. **Also a real bug fixed:** day / quota / bank were three
  locals set once at load and never written — the board said DAY 1 and the
  starting bank all run. It now listens to PhaseChanged and the per-player
  state push (`TradeResult kind = "state"`), like the HUD.
- **The raccoon** — rebuilt in Blender (`batch_f3b.py raccoon()`): one
  metaball-blended body (low chest, back rising to a high round rump, heavy
  haunches, short neck, broad head), short thick dark legs with hands and
  long hind feet, pointed white muzzle, black mask + forehead stripe, white
  brows and cheek ruffs, white-rimmed ears, a thick bushy ringed tail
  trailing low. 0.75 wide x 1.02 tall x 2.84 long (was ~1.6 tall on sticks).
  Previews: `assets/preview/RCN_Raccoon*.png`. Code is ready for it:
  `buildRaccoon` frames the new template from **RCN_Nose at (0, 0.52,
  -1.255)** when the template has `RCN_Muzzle`, else the batch-12 RCN_Head
  rule; RCN_Body kept (the SHOO prompt). World's batch-12 test handles both.
  PropColors regenerated (RCN_Paw, RCN_Muzzle; colours only apply at import).

**To do when Studio is free:** InsertService:LoadAsset(130012012804448) in
EDIT, parent its model to Workspace as `_BrokeStreet_BatchF3b`, paste
`assets/import_props.luau` (IMPORT_NAMES has it; RCN_/TTS_ prefixes replace
the batch-12 templates). Save the place. Then run `WorldLooks`, `World`
(batch 12 test) and `Memes` (raccoon + things to say).

**Measure later (Client datamodel, in Play):** the counter display — its
world height vs a standing camera, that it clears the hopper notes and the
wall behind the desk, its front SurfaceGui Face faces the room, the count's
TextBounds at 15-20 studs (want >= 14 px at 1393x841); the quota board — each
label's TextBounds from 30 studs (values ~22 px, header ~15, labels ~12 by
arithmetic), that DAY / BANK / QUOTA change after a trade and at the bell,
DAY X OF N with the real dayCap; the flipchart — look at it once (the rays
in WorldLooks prove nothing covers the page, not that it looks right).

## 2026-10-06 — F5: the shop says what things do and where

**Status: WRITTEN + SYNTAX-CHECKED (lune) + selene clean of undefined names.
Studio NOT RUN** (the owner was playtesting). Lune: `tools/howtouse_check.luau`
passes (16 logic checks on a fake Config; then the real source: all 13 Robux
skus and all 10 cosmetic slots have a row, 24 strip lines, the longest 36
characters). Studio suite written: `hook:Invoke("tests", "start", "ShopHelp")`
(5 tests; the last is LIVE). Every edit is labelled `-- OCT6 F5`.

Her questions: "Where do I equip the wardrobe stuff? What happens with Gold
Flex? Extra loadout slots — I think it's infinite. What is the Floor Boss?
What is the corner desk for?"

**Built:**
- **(a) A HOW strip on every menu shop card** (all passes, products, the
  Wardrobe suits, the loadouts, every Cash item): one line along the bottom,
  the label grey and tracked, the value white — "SIT · The gold corner desk,
  by the window", "WEAR IT · Shop > My Wardrobe > EQUIP", "IN HAND · Your
  money gun turns gold", "PRESS · T on the floor: the emote pad", "WHERE ·
  The vending machine, on the floor", "FIRE IT · EQUIP. Press G once a day"…
  `ShopKit.card` takes an optional `how = { cap, text }` and grows by
  `ShopKit.HOW_H` (26); the menu grid's cells are `CARD_H + HOW_H`. The desk
  shop, the machine and MoneyCard pass no `how` and are unchanged. Copy:
  `Config.HOW_TO_USE` (ConfigLate tail), read through new `shared/HowToUse`
  (SKU rows, SLOT rows for Cash items by kind, ITEM overrides).
- **(b) The HOW TO USE card** (new `UI/HowToCard`, MoneyCard's pattern:
  navy, gold edge, white steps, Scale shell that grows to fit, DisplayOrder
  95, CLOSE / Esc / B). Shown by new `client/HowToUse.client` on every
  PurchaseUpdate "granted" (a real purchase or a Studio dev grant) for any
  row with `steps` (every pass; not the floor products — the moment is the
  receipt), and by MenuController after a Cash buy (buying also equips it).
  In the menu its MY WARDROBE button opens the wardrobe view; on the floor
  there is no button and the steps say where to go.
- **(c) MY WARDROBE**: a gold button under the shop banner (with a white
  line, "Everything you own, with its EQUIP button. One per slot."). It turns
  the same page into an equip screen: only what you own (Cash items; the
  four suits while the pass is yours), then the loadouts (owners) and the
  nameplate (Floor Boss); no Robux section, no codes. The header says MY
  WARDROBE; the button becomes THE WHOLE SHOP. Nothing owned: "Nothing yet.
  The fern is 1,000 Cash." `Menu:openWardrobe(on)`.
- **(d) Loadouts say three**: section sub "Three saved outfits. Not more.",
  cards "LOADOUT 1 OF 3" … "3 OF 3", strip "HOW · SAVE what you have on. WEAR
  it later". **[HER CALL] the pass is renamed "Three Loadout Slots"** (id
  still 0, so nothing on Roblox changes; MONETIZATION_SETUP §2 row 8 and
  row 13 updated, the Save refusal text too). Revert = delete the `do … end`
  at the end of the OCT6 F5 block in ConfigLate.
- **(e) The plaque**: `Config.PASSES.PLAQUE_REST = "RESERVED · FLOOR BOSS"`
  (the corner desk's front plaque at rest; the wedge on top still says
  RESERVED; an owner sitting still puts their nameplate on both). The
  builder (`Services/CornerDesk`) writes the same words. A non-owner who
  sits is still stood up, and now gets a card: "RESERVED · FLOOR BOSS / The
  corner desk comes with The Floor Boss pass. It is in the shop." (closes
  itself after 6 s; at most once per 8 s per player:
  `Passes:_tellReserved` → PurchaseUpdate `{ kind = "reserved" }`).
- Also: the NAMEPLATE slot's section line said "The plate on your desk";
  Wardrobe floats it over the head. Now "Over your head, with your name".

**Hotbar wording (lane F4, in parallel):** every line about tools says "in
your hotbar" / "Press its number to hold it" (Config.HOW_TO_USE.SLOT.tool,
PASS_GOLD_FLEX, BUNDLE_EXECUTIVE). If F4's hotbar lands with other words,
change them there only.

**To measure in Studio (not done):**
- 🟠 Run `ShopHelp` (5) and re-run `Passes` (the rest-text test now reads
  RESERVED · FLOOR BOSS through Config; it should still pass).
- 🟠 The menu shop at 1393x841 with the four grants: every card's HOW strip
  `Text.TextFits` true and its TextBounds.Y >= 14; the chip, EQUIP, SAVE
  OVER and the eyebrow sit above the strip's hairline (nothing overlaps);
  the grid cells are 182 logical tall. At 3 columns (a content column >=
  1020 logical) the 36-character lines may truncate ("…"): check, shorten
  the copy if so.
- 🟠 MY WARDROBE: with nothing owned (the empty line), with a few Cash items,
  with the Wardrobe and Loadout grants (suits shown, loadouts last); back to
  THE WHOLE SHOP restores the Robux section and the bundle-card rule; the
  scroller opens at the top.
- 🟠 The HOW TO USE card: dev-grant each pass from the menu (the button
  opens MY WARDROBE) and on the floor (no button); buy a Cash item in the
  menu; text >= 14 px, the shell fits its steps at 1393x841 and on a phone.
  Esc/B close it (in the menu B may also step the menu back — check).
- 🟡 The plaque: "RESERVED · FLOOR BOSS" on a 4.4 x 0.8 stud plate is
  TextScaled, so the letters are smaller than "THE CORNER DESK" were. Read it
  from the nearest station; if it is too small, the plaque can grow
  (`FBD_Plaque` size in CornerDesk + the Blender TODO) or drop to "FLOOR BOSS".
- 🟡 Sit in the corner desk without the pass: stood up, the card shows once.

**Files:** new `src/shared/HowToUse.luau`, `src/client/UI/HowToCard.luau`,
`src/client/HowToUse.client.luau`, `src/server/Dev/Tests/ShopHelp.luau`,
`tools/howtouse_check.luau`; edited `src/shared/ConfigLate.luau` (appended
block), `src/client/UI/ShopKit.luau` (card `how`, `HOW_H`; old callers
unchanged), `src/client/UI/Menu.luau`, `src/client/MenuController.client.luau`,
`src/server/Services/Passes.luau`, `src/server/Services/CornerDesk.luau`,
`src/server/Services/Save.luau` (two message strings),
`docs/notes/MONETIZATION_SETUP.md`.

## 2026-10-05 — M1: things people buy

**Status: WRITTEN + SYNTAX-CHECKED (lune) + selene clean of undefined names.
Studio NOT RUN** (the owner was playtesting). Three lune logic checks were run
and pass: `tools/moneyrules_check.luau` (36 checks: the bundle rule, the shop
order, the queue, the first-purchase rule), `tools/monetization_check.luau`
(the real Purchases + MoneyMoments under a fake `game`: the bundle owns and
delivers the five, Gold Flex lends the gun, a moment's receipt is granted
once, the second one queues, the 45 s gap, the bell guard, no SetPieces = not
taken) and `tools/emote_fk_check.luau` (THE DESK MOVES' hands, by forward
kinematics). Studio suite to run: `hook:Invoke("tests", "start", "Monetization")`.
Dev panel → PLAYTEST → **8 · MONEY** has every row free in Studio. Nothing
published, no product or pass created: every new row is `id = 0`. Every edit
is labelled `-- M1 (2026-10-05)`. Setup for the owner: `docs/notes/MONETIZATION_SETUP.md` §6.

**Built:**
- **MAKE IT RAIN** (`PROD_RAIN`, 99 R$): 20 s of the money gun's notes over
  every desk, each with the buyer's headshot (Gold Flex's face code), the PA
  banner *COURTESY OF {name}* / "The ceiling is paying out. The Bank has not
  moved.", the cash register (`SOUND_USE.MONEY_RAIN = "audiojoiner"`), global.
  New `FX.MONEY_RAIN` (one packet per beat, all desks) in `client/Interact`.
- **THE BAND** (`PROD_BAND`, 149 R$): `SetPieces:chimpBand` (the chimp band's
  props and route), banner *HIRED BY {name}*. No freeze (unlike NOISE_COPS).
  Waits for a fortune chimp band already out.
- **RING THE BELL** (`PROD_BELL`, 49 R$): `BEL_BellStand` built FROM CODE at
  boot (`MoneyMoments.buildStand`, floor place only) 7 studs out of the lift
  and 7 to one side, the first of six spots measured free with
  GetPartBoundsInBox. The bell rocks, everyone hears it, banner *RUNG BY {name}*
  / "Somebody has rung the bell. Nothing has happened." The client puts a
  RING THE BELL · <price> R$ prompt on the plinth while it is on sale.
- **The queue** (`Services/MoneyMoments`, rules in `shared/MoneyRules`): one at
  a time per server; 45 s after a rain/band, 8 s after a bell; nothing starts
  in the last 15 s (+ its own length) of a trading day. A purchase is granted
  at once and queued; the buyer gets "Paid. You are next." / "Paid. N ahead of
  you." The shops show NOT YET for rain/band past 8 waiting.
- **A Round For The Floor** is also sold in the desk shop's new third section
  **FOR THE FLOOR** (with rain and band, Robux, never the Bank) and as a card
  at **THE LEAVING DO** (CASHOUT). The vending machine panel now lists every
  floor product (scrolls sideways past two).
- **THE EXECUTIVE PACKAGE** (`BUNDLE_EXECUTIVE`, pass, 699 R$ — her call; the
  five are 895): `includes` the five; Purchases treats owning it as owning
  each (`ownsPass`, `ownsPassCached`, delivery, dev grant). The menu card is
  shown only to players owning at most one pass (`showMaxOwned = 1`).
- **THE DESK MOVES** (`PASS_DESK_MOVES`, 99 R$): SLOW CLAP, SELL (phone to the
  ear, the other hand out), THE DESK LEAN (back, hands behind the head), FINGER
  GUNS. `shared/EmotePoses` + Mechanics: each emote asks ITS pass; the pad's
  list is per player and rebuilds when a pass lands.
- **Quick wins:** (a) GOLD FLEX now lends the money gun while owned
  (`row.lends`, `Interactables:lend`, Passes) — desc: "A gold money gun, yours
  while you own the pass…"; (b) `shared/RobuxPrice` reads live prices
  (GetProductInfo, cached 10 min, Config fallback) in the menu, the machine,
  the desk shop, the cards and the bell prompt; (c) the menu's GAMEPASSES order
  is `Config.ROBUX_SHOP_ORDER` (Signing Bonus first); (d) the first-purchase
  card: SHOP phase after a survived day, once ever (`settings.offerSeen`,
  additive), never to a payer, no timer, CLOSE / Esc / B.
  Also Q4: the Signing Bonus note is now "About six days of Cash, on day one."

**Known / to check in Studio:**
- 🟠 The emote angles were found on a standard R15 BLOCK rig by FK. On a
  catalog body (her avatar) the hands may be off by a few tenths, like the
  chant's were before calibration. Run 8 · MONEY → each emote; adjust
  `POSES.PHONE_EAR / LEAN_A / CLAP_* / GUNS_*`.
- 🟠 The bell stand's spot is measured at boot, not chosen by eye. Look at it
  (8 · MONEY → STAND ME AT THE BELL); if it is ugly, tune
  `MONEY_MOMENTS.BELL.STAND_FROM_LIFT / SIDE`. It is Parts (a Blender bell is a TODO).
- 🟡 SOUND (her feedback loop): RING THE BELL plays **"ding"** as a placeholder
  (the clip on the soundboard marked ???) — is it a bell? The slow clap is
  silent (`MECHANICS.CHANT.CLAP_ID = 0`, her audio). Trims:
  `MONEY_MOMENTS.RAIN/BAND/BELL.VOLUME`.
- 🟡 A queued moment is lost if the server closes before it plays (the buyer
  was charged). With a 4-player floor the queue is short; a refund-free fix
  would be saving the queue, not done.
- 🟡 The chant pill still says THE CHANT for a player who owns only THE DESK
  MOVES (S4 owns that pill's text binding). Rename to EMOTES if she agrees.
- 🟡 The menu repaints a fetched live price on its next paint, not the moment
  the fetch lands.
- ⚪ Observed, not mine (S1's lane): with `ENFORCE_COSMETIC_OWNERSHIP` false
  Main sets no ownership check, and S1's `_owns` now fails CLOSED for paid
  items when there is none — so the Cash money gun / cheque may currently be
  given to nobody. Gold Flex owners get the gun either way (lent).

## 2026-10-05 — S1: security and data safety

**Status: WRITTEN + SYNTAX-CHECKED (lune) + selene clean of undefined names.
The Studio tests are NOT RUN YET** (the owner was playtesting; Studio was not
used). `tools/remoteguard_check.luau` (lune, pure logic) was run and passes.
Nothing published. Full write-up, per remote and per Save finding:
`docs/notes/LAUNCH_AUDIT_2026-10.md` → "S1 — every remote handler" and
"S1 — Save internals". Every edit is labelled `-- S1 (2026-10-05)`.

**Fixed, highest first:**
- 🔴 **A NaN trade order wiped the shared Bank.** `margin = 0/0` passed every
  `<= 0` check, `Bank:debit(NaN)` passed, the Bank became NaN, the run
  collapsed for everyone and NaN reached history and the boards. Now refused
  at the remote (finite, ranged, typed), in `Trade:openPosition`, and in
  `Bank:credit/debit/seize`; Save only stores finite numbers.
- 🔴 **Rollback on a quick rejoin / teleport**: Save force-stole a FRESH session
  lock after ~4.8 s. Now never live (wait ≤25 s, then refuse the join with
  "Your last session is still being saved. Rejoin in a minute. Nothing is
  lost."); stale locks still taken; Studio keeps the old force. Autosave
  refreshes the lock of clean profiles; a mid-load leaver's lock is released.
- 🔴 **Teleports went ahead when the save handoff failed** — now only players
  whose handoff succeeded teleport (MENU: the rest play locally; GAME: retried).
- 🔴 **Three DataStore failures turned saving off for the whole server, silently.**
  Now retried; only an API-access refusal goes in-memory. Budget-aware waits,
  coalesced writes (3 s), autosave jitter, leaderboard cache (60 s).
- 🟠 Dev tooling in live servers (P0-4): `Services/DevGate` — destructive actions,
  previews, grants and RUN TESTS only in Studio or a private server with only
  developers in it. INFO / state / report / MATCHMAKING SELF-TEST stay live.
  `Config.DEV.LIVE` unchanged. TestRunner re-checks. Non-devs never see
  internal error text. BANK/HEAT/MARKET actions require a dev-tainted run.
- 🟠 `Services/RemoteGuard` in front of all **12** client->server handlers (the
  audit counted 9), with typed/finite/length checks per remote. Basketball
  NaN aim; interact slots; chair ±inf; Party brute force (state changes ≥1 s,
  shared join budget); `_owns` fails closed for paid items; TeleportData
  `display` names never shown.
- 🟠 Fallback runs paid menu players who were not in the run — now the roster.
- 🟠 Failed load now SAYS so on the menu (error line + settings footnote).
- 🟠 Retired cosmetic ids were deleted from saves — now kept (hidden).
- 🟡 Receipts (verified sound) — no grant into an unsaveable profile; the
  effect runs once per PurchaseId.
- 🟡 Soft shutdown: a GAME server closing mid-run sends everyone to the MENU.
- 🟡 MemoryStore lobby registry recovers after 30 s instead of never.
- 🟡 Added: schema `MIGRATIONS` hook; unknown/newer fields preserved; daily
  backup in a NEW store `BrokeStreetProfileBackups_v1` (newest 3,
  `save:backupsOf(userId)`). Existing keys and stored shape unchanged.
- ⚪ Leak fix: Heat `contrib` cleared on leave. NOT changed on purpose:
  Heat `_jailed` (self-expiring; clearing it on leave would let a rejoin walk
  out of the cell) and the Stunts `ledger` that StuntsFlex writes (cleared at
  every TRADING start, and kept across a rejoin by design — "leaving and
  rejoining is not a second stunt").

**Run these in Studio (nothing else):** `SaveSafety` (15), `RemoteFuzz` (11),
`Purchases` (3 new at the end). RemoteFuzz starts a dev-tainted run and only
sends payloads that must be refused; SaveSafety uses fake stores only.

**Known, not done / for the owner:**
- Live only: the lock refusal kick, the soft shutdown and the handoff retry
  cannot be exercised in Studio (no teleports, no second server). Check on
  the first private publish with two accounts (rejoin fast; START a run).
- The menu client shows `LaunchRun { reason = "shutdown" }` like any return;
  a dedicated "the server is restarting" line would be a client (lane C) job.
- `PartyRequest` still drops anything inside its 0.2 s gap (pre-existing): a
  slider that sends while dragging can lose its LAST value. Send on release.
- Backups are restore points, not an automatic restore: restoring a player is
  a deliberate owner action (read `save:backupsOf`, write by hand).

## 2026-10-05 — S2: reasons to come back

**State: written + syntax-checked (lune syntaxcheck OK on all 11 files;
`tools/retention_check.luau` 84/84 logic checks pass on a fake clock).
Studio tests NOT run (`Dev/Tests/Retention.luau`, 13 tests, fakes only).
Never published. No badges or products created.** Audit rows P1-3, P1-4,
P1-5, P1-10 and P1-12 are marked in `docs/notes/LAUNCH_AUDIT_2026-10.md`.

- **New files.** `src/shared/RetentionRules.luau` is the pure logic: UTC day,
  ISO week, streak, the daily three, rank, stat badges, weekly packing and the
  invite string. `src/server/Services/Retention.luau` is the service.
  `src/client/UI/MenuRetention.luau` draws the menu pieces with the menu's own
  `Menu.kit` and ShopKit. Also `src/server/Dev/Tests/Retention.luau`,
  `tools/retention_check.luau` and `docs/notes/BADGES_SETUP.md` (the owner's list).
- **Edits to shared files (small, all labelled `S2 (2026-10-05)`).**
  - `Save.luau`: an additive `retention` field. It is in the type, in
    `defaultProfile`, in `sanitise` (via `RetentionRules.sanitise`), in the
    `_write` payload and in `view`. No existing key changed.
  - `ConfigLate.luau`: the block at the end adds BADGES, CAREER_RANKS,
    RETENTION and GROUP_REWARD. It also wraps `Config.passCosmetic` so it finds
    the lanyard.
  - `Main.server.luau`: one guarded install block after Analytics.
  - `Wardrobe.luau`: the lanyard builder. A worn nameplate now has the rank
    engraved under the name.
  - `Menu.luau`: `Menu.kit` and two `LB_TITLE` rows.
  - `MenuController`: one guarded install.
- **Badges (P1-3).** There are 13, all with id 0. The profile records each
  earned key whatever the id is. Badges are awarded (UserHasBadgeAsync first,
  pcall'd, once per session) only when the id is above 0. Earned badges are
  awarded on the next join, so filling the ids in later loses nothing.
  WELCOME, FIRST_DAY, SEVEN_QUOTAS, STREAK_7 and RANK_VP come from saved stats.
  Everything else is counted from events from now on.
- **Hooks into other lanes, without editing their files.**
  - `trade:onClosed`, `heat:onStep("jail")` and a Round phase listener
    (SETTLEMENT passed = quota; CASHOUT = THE LEAVING DO).
  - Mechanics' `ggSay`, `_bossEnd` and `_veraSay` are wrapped on the
    instance. Each wrapper calls the original and returns what it returned.
    `extra.glitch` counts as meeting Vera.
  - The Interactables bull handler is wrapped.
  - Save's `passOwnership` (set by Passes), `awardRun` and `handleRequest` are
    wrapped on the instance.
  - **If lane B renames any of those Mechanics methods, that badge silently
    stops.** The Studio test covers the wrapping, not the real names.
- **Login streak / challenges (P1-5).**
  - The day boundary is UTC midnight on the server clock only. A clock that
    goes backwards pays nothing, resets nothing and rerolls nothing.
  - The streak is paid on the first loaded profile of the day, and at
    midnight for anyone still online. It is never paid on a `__noSave` or
    handed-off profile.
  - The daily three are seeded by (UTC day, userId), so rejoining cannot
    reroll them. Each pays once (`paid` flags are saved).
  - A DEV-TAINTED run counts for nothing.
  - Cash ladder: 1,000 → 5,000 over 7 days. Challenges pay 1,500–3,000.
    Economy check for the owner: a daily player gets roughly +8–12K Cash a day
    on top of runs.
- **Invite (P1-4).** INVITE is on the lobby code panel. It calls
  `CanSendGameInviteAsync`, then `PromptGameInvite` with LaunchData
  `party:CODE`. In the MENU role, Retention reads `GetJoinData().LaunchData` and
  calls `party:joinByCode(plr, code, true)` one second after the join. Live
  servers only: Studio cannot send invites.
- **Group (P1-10).** *The Company Lanyard* (kind `neck`, so it shares the slot
  with The Ice) is worn while the player is in group OWNER_GROUP_ID.
  - Membership is checked with IsInGroup on join, and with GetGroupsAsync on
    "I joined" (10 s cooldown).
  - The player attribute `BSGroupMember` drives the shop card. Non-members see
    a JOIN / FREE chip, which opens `GroupService:PromptJoinAsync` and then
    re-checks. Members see EQUIP / EQUIPPED.
  - The lanyard is never written into `cosmetics`, so leaving the group takes
    it off.
- **Progression (P1-12).** Ranks run Intern → Analyst → Associate → Vice
  President → Director → Managing Director → Partner. Each rank needs lifetime
  days AND lifetime Cash.
  - The rank is shown on the TODAY card and set as the `BSRank` attribute.
  - It is engraved on a worn nameplate and on the lanyard card.
  - The leaderboard gets two tabs, WEEK · SOLO and WEEK · GROUP. Each is an
    OrderedDataStore per ISO week, with the same packing as the best-run
    boards, written with UpdateAsync keep-max.
  - The tab row is laid out in Scale now: 5 across when wide, 3 + 2 when narrow.
- **TODAY card (menu, title screen).** It sits under the four rules, full
  width. When wide, career and streak are on the left and today's three on
  the right (progress, +$ in gold, PAID in green). When narrow it is one
  column. Grey is used only for captions.
- **To check in Studio (and nothing here has been seen yet).**
  - Run the `Retention` suite.
  - Measure the TODAY card at 1393x841 and at 375x812. Text must be at least
    14 px. The note lines in the narrow layout may need 2 lines in about
    31 logical px.
  - The INVITE button must not overlap a six-character Luckiest Guy code on
    the code panel.
  - Check the 5 tab labels fit at 0.2 width.
  - Check the shop's JOIN THE GROUP section sits second, under the banner.
  - The rank appears on the gold nameplate (it re-dresses on the extra sync).
  - Check the lanyard's position on R15 (NeckAttachment offsets copied from
    THE_ICE). **Done 2026-10-16** (HANDOFF_2026-10-10 §19): measured with
    rays on a default R15 and on her avatar; now fitted per torso (Wardrobe
    `fitChest`).
- **Blender TODO:** the lanyard (strap, clip, card) is Parts. **Done 2026-10-16:**
  LAN_Lanyard (Blender batch 17), the Parts card kept invisible for the Engraving.
- **Not done:** badge icons (the owner), ExperienceNotificationService
  reminders (P2-3), a friends-in-party bonus.

## 2026-10-05 — S4: touch and gamepad

**State: written + syntax-checked (lune, 24 files OK). Studio NOT run, nothing
measured, never published.** LAUNCH_AUDIT P1-8 / P2-1 plus the platform
audit's six follow-ups. Full table and the Studio measuring list:
`docs/MOBILE_CHECKLIST.md`.

- New `client/UI/InputHints.luau` (device mode, key/pad/touch glyphs,
  `hitPad` 44 px touch targets in Scale, gamepad `focus` + gold selection
  ring, `safeInsets`, `thumbZones`, navy/gold CAS touch buttons). Test any
  device on desktop with the LocalPlayer attribute `BS_ForceInput`.
- Every player bind now has a pad button and a touch way: phone D-pad up,
  THUMP/CHANT LB, stunt RB, paper D-pad right + on-screen PAGE (was R only),
  chair SPIN L/R hold buttons + D-pad, B closes phone/terminal/desk shop/
  machine/PA chooser and is BACK in the menu. Non-E prompts -> ButtonY
  (server Stations + pen, and a client net in `InputPolish.client`).
- Key hints follow the device: "E   CLOSE", "THUMP   T", "THE CHANT   T",
  phone P chip, stunt G box, chooser and paper footers, "Click to eat it".
- DeskShop had NO close control (Escape only): added a CLOSE pill.
- Thumb zones: phone peek moved left of the jump button on touch; chant pill
  and stunt chip move to the right edge on touch (they sat in the thumbstick
  zone).
- Notch: Terminal shell, Menu margin, Phone margin respect DeviceSafeInsets
  (HUD already did). Alerts/Stunts/DeskShop/CallCard do not yet.
- LOW EFFECTS: `UI/Quality` + `InputPolish.client` (particles x0.35, no light
  shadows, half the lasers, duplicate crowd extras hidden; local only).
  Menu SETTINGS slider AUTO/ON, saved as `settings.lowFx` (Save.luau).

### ⚪ Open (S4)
- 🟠 Measure everything in MOBILE_CHECKLIST §3 (device emulator; nothing was).
- 🟡 Terminal's small controls (steppers, pips, positions CLOSE) have no pads.
- 🟡 PA chooser predicted ~6 px taller than a 390 px phone.
- 🟡 Desk shop cannot be reopened once closed in a SHOP phase (as with Esc).
- ⚪ Menu sliders cannot be moved with a pad; pad taps skip the button click sound.

## 2026-10-05 — S3: analytics and error reporting

**State: written + syntax-checked (lune), Studio tests NOT run yet.** The suite
(`Dev/Tests/Analytics.luau`, 14 tests over a fake AnalyticsService) also ran
in a lune harness with stubbed Roblox globals: 13 pass, the live-install test
skips there. Run in Studio: `BS_Debug:Invoke("tests","start","Analytics")`.
Never published. Launch audit P1-1 and P1-2.

**What:** `Services/Analytics.luau` on AnalyticsService — the onboarding funnel
(15 steps, new players only), Cash/FirmBank/Robux economy events with skus,
progression per difficulty (Start/Complete/Fail, ending in a field), 9 fixed
custom events (Liquidation, Arrest, Bail, RandomEvent, Stunt, PassOwnedAtJoin,
RunEnded, ServerError, ClientError), and error reporting: server
`ScriptContext.Error` + a client channel (`ClientTelemetry` remote,
`client/ErrorReport.client.luau`, `client/UI/Telemetry.luau`), deduplicated
and rate-limited, kept in a 50-entry ring buffer shown in the dev panel at
**INFO · ERROR LOG** (and **INFO · ANALYTICS** for the budget and last
events). Studio sends nothing (debug log + `[Analytics:studio]` prints;
`Config.ANALYTICS.STUDIO_LOG`). Settings: `Config.ANALYTICS` at the end of
ConfigLate. What to read on the Creator Dashboard: `docs/ANALYTICS.md`.

**Hooks (one pcall line each, `-- S3`):** Trade:openPosition, Save
(awardRun, addCash, redeemCode, buyCosmetic), Shop:purchase, Stunts:_perform
+ the StuntsFlex / StuntsSpectacle overrides, EventDirector:request,
Purchases (receipt grant, pass purchase, passes at join), Tutorial.luau
(start, each card, end), MenuController (menu shown), Remotes
(`ClientTelemetry`), Main (one guarded install block before PlayerAdded).
Round phases, trade closes and Heat's arrest steps come through the existing
listeners — no edits to Round or Heat.

**Calls made (nobody to ask):**
- Onboarding only for profiles with no finished run; "Joined" waits up to
  20 s for the profile. Veterans never enter the funnel.
- Robux purchases are economy Sinks of a "Robux" resource (ending balance 0,
  transaction IAP), because no product grants Cash. Revenue itself is on the
  Monetization page.
- Stunt *use* is a custom event; stunt *purchase* is the Cash sink in
  buyCosmetic (stunts are cosmetics). The in-run shop is a "FirmBank" sink.
- RandomEvent is server-wide; it is logged against one player in the run
  (Roblox needs a player on every event). `STUNT_*` notes are skipped there.
- Dev-tainted runs log no progression/custom run events.

**Unverified / to check in Studio:** the suite; that ClientTelemetry exists
before the first client error (early boot errors may be dropped); the exact
Enum names (`AnalyticsEconomyTransactionType.IAP/Shop/Gameplay`,
`AnalyticsProgressionType`) — looked up by pcall with string fallbacks.
`Save:addCash(reason)` uses the reason as the SKU: keep reasons a short fixed
set (Roblox groups SKUs past 100 into "Other"). If the tutorial's "n / 7"
count changes, change `ANALYTICS.TUTORIAL_STEPS` with it.

## 2026-10-05 — S5: the tutorial teaches liquidation; store copy

State: **written + syntax-checked (lune syntaxcheck OK), Studio NOT run.**
Never published.

- **Tutorial (LAUNCH_AUDIT P1-11), `src/client/UI/Tutorial.luau` (edits
  labelled `-- S5`).** A new beat 6 / 7 between CLOSE and HEAT, on the same
  fake chart: the controls go to x50 at $10,000 on the asset they just sold
  ($500K notional, inside the x100 tier, so the real chip is live); the ring
  sits on the REAL order preview's liquidation row (`term.pvLiqRow`, i.e.
  shared/OrderMath = Trade.luau's arithmetic) with "If the price touches this
  number, the desk closes it and keeps the whole stake."; OPEN x50 opens it at
  the preview's own fill; the card names the line from the preview's own text
  ("Liquidation at <price>. It is -1.9% away. That is not far.") and rings the
  position row while the price falls ~0.5%/s (the real risk bar and the
  LIQUIDATION RISK bar do the rest); at the preview's liquidation price the
  position goes for the whole stake (as Trade:closePosition settles a
  liquidation), the real LIQUIDATED splash goes up, and the card says
  "That was x50. The firm has noted it." Pressing close during it says
  "TOO LATE. THAT IS THE LESSON." If the fake price never reaches the line it
  is taken after 10 s anyway. Steps renumbered /7. The QUOTA was already
  taught (step 2), unchanged. "PRESS LONG" reads "TAP LONG" when
  `UserInputService.PreferredInput` is Touch (pcall'd; falls back to
  TouchEnabled and no keyboard). SKIP unchanged on every step; the film beats
  are untouched. Adds ~8-10 s to the tutorial.
- The fake bank now ends about $10,000 lower (was $49,996 measured
  2026-10-01; expect ~$40K). The joke (the firm's cut, the fee for the fee)
  still uses the first trade's profit.
- **No tutorial tests exist** (grep of `src/server/Dev/Tests` for Tutorial: none;
  it is client-only and checked by hand via the dev panel's PLAY THE TUTORIAL).
- **To measure in Studio later:** (1) the x50 chip goes gold and the preview
  row shows LIQ. LONG with a red % at step 6; (2) the ring sits on the
  liquidation row and the card does not cover it (the row is in the right-hand
  column, so the card should go to its left); (3) the price reaches the line
  in ~4 s and the liquidation happens AT the shown price (within a tick),
  not at the 10 s timeout; (4) the risk bar fills and the LIQUIDATION RISK
  warning appears before it goes; (5) the LIQUIDATED splash shows -$10K and
  the bank drops by $10,000; (6) step 7 (HEAT) and the joke still run, and
  the leverage is back on x10; (7) SKIP during the fall tears everything down;
  (8) "TAP LONG" on the phone emulator, "PRESS LONG" on desktop; (9) total
  length still feels short.
- **Store page (P1-9): `docs/notes/STORE_PAGE.md`.** Description (874 of 1,000
  characters, hook first line "One bank account. Four traders. Someone is
  about to press x100."), five alternative hooks, genre (Simulation; pick the
  subgenre from the dashboard's list), search terms, and a thumbnail shot
  list (A elevator cop, B two faces / one number, C carried out after one x100
  trade, D the sneeze, E the money gun, F the cell). Owner pastes it at
  publish.

---

## 2026-10-05 — sounds come from everywhere now

The owner: "in some situations the sounds seem like they're coming from
random places … you have to be looking in a certain direction for the sound
to play." Cause: almost every bank sound was parented to a part (the
sneezer's head, the chimp, the intern, a point Attachment on the ceiling),
so Roblox panned it by camera direction and rolled it off by distance. A
punchline behind the camera or across the floor came out of one ear, faint.
Never published.

**The fix (shared/SoundBank, Config.SOUND_PLAY at the end of ConfigLate):**
bank sounds are **global by default**. `where` is now only the logged
source (`history[i].source`); the Sound goes to `Workspace.BS_BankSounds`
(server) or `SoundService.BS_BankSounds` (client), which play with no 3D.
A sound is positional only when its bank entry or the call says
`positional = true`, and then it gets `RollOffMinDistance = near` (default
`SOUND_PLAY.NEAR` 30) with an InverseTapered roll-off, so it is never faint
inside the office. Trims, fades, loops-with-a-gap, `exclusive`, the
SFX group / slider, `AUDIO_GAIN.SFX`, and the music ducking (the `BS_Duck`
tag) are unchanged; `SOUND_PLAY.GLOBAL` (1) is a new knob for the global ones.

**What is what:**
- **global** — sneeze, desk-flip landing, the chimp's drums, mog walk-up,
  the mango line and laughs, the cameras, the SNAP wooshes, Verity's
  greeting, the chest-thump (chant and emote), GG EZ, the fire alarm,
  the siren, glow-up aura, air horn, LARP song, the cash register, the
  leaving-do horn. Client ones as before (GRR post, REPLY ALL).
- **personal** (`SOUND_PLAY.PERSONAL`: LIQUIDATION, BULLET_TIME,
  LIQUIDATED_DROP, BODY_DROP, PEEL_SLIP) — about one player's body. The
  server puts the Sound in **their PlayerGui at full volume** and a copy in
  **every other player's PlayerGui at x `OTHERS` (0.45)**: everyone sees the
  slip / the ragdoll, so everyone hears it, quieter. A PlayerGui exists on
  its own client only, so nobody hears two copies. The owner is
  `opts.owner`, else whoever's character `where` is in.
- **private** (`SOUND_PLAY.PRIVATE`: HR_STICKER) — the HR room is glass,
  "nobody can hear": only the player in the meeting hears it. Client-played
  sounds (A's texts, a purchase, FACEPLATE) were already private.
- **positional, kept on purpose (2):** the **desk phone** (which desk is
  ringing is the point; near 45, range 220, Interactables now sets the
  roll-off from the bank) and the **forklift**'s reversing beeper (a moving
  thing in the break room; near 50, range 220).

**Double play:** none — no moment is played by both server and client
(checked every SoundBank call site), and personal copies go to distinct
PlayerGuis.

**Tests:** Sounds updated for the new parenting — the API test plays every
loaded bank sound at a part and asserts it is on the part only when the
bank says `positional`; a personal / private sound lands in the owner's
PlayerGui with one 0.45 copy per other player (0 for private); every
test's settle fails if any server play went 3D without opting in, or a
PlayerGui sound folder is left non-empty. Mechanics' VERA check reads
`ball.song` (global) instead of a Song under her ball.
**Studio, Play, 1 player:** Sounds **16/16** (295 s); Mechanics + OfficeDrills + Config **36/36** (311 s). On the Client: a server-played personal Sound in the PlayerGui and a global one in Workspace both play (TimePosition advancing).

**Not changed (not bank sounds, still positional):** the elevator ding
(ArrestStaging, range 140), the champagne cork (Stunts, 90), the emote
beat thuds (MechanicsEmotes, 70), the interaction clicks
(client/Interact, 70, played near you). Say if any of those read wrong.
Untested with 2+ players: the 0.45 copy for others is measured on the
instances (1 player in Studio has 0 others).

## 2026-10-05 — pacing: fewer, more varied events

Owner, after a playtest: "a lot of events ... the same events ... it's just
certain ones that play." Investigated first (EventDirectorSim under lune,
40 seeds x 7 days x 3 difficulties, 1 and 2 players), then fixed in the
EventDirector. Never published.

**Root cause of "the same events": not the RNG — the structure.**
- RNG: no event pick is seeded with a constant, the day number or a shared
  boot time. Every service built its own `Random.new()` (Roblox seeds an
  unseeded Random from its own entropy) or used `math.random`. The only
  constant seeds are décor (Wardrobe's award wall `Random.new(11)`) and
  test-only seeds. Not the cause; seeded explicitly anyway (below).
- The pick: the big pools (17 Fortune rows, 27 colour rows, 9 market rows)
  were uniform/weighted with NO memory, but they were not what the owner
  saw over and over. Ten single-event daily schedulers each rolled their own
  coin every day, independent of yesterday: the morning debrief (every
  day from day 2 whenever anyone won/lost; solo, the BIG HEAD every
  profitable day — the old sim did not even model that), THE SNEEZE 60%,
  REPLY ALL 50%, THE MONEY PILE 45%, the ASSEMBLE SHOT (solo: any day you are
  up 250), the drills (one of FIRE/HR/ELEVATOR ~60% of days), VERA's three
  tips EVERY day for every player, the desk phone every 45-80 s.
  Those ~10 kinds were ~57% of all real starts (Broker, 2 players), and
  **24 of every 100 starts were the same event as the day before**.
- Volume: 13-16 things in a 300 s day (2 players), 10-12 solo. Two thirds
  were the ambient pop-ups (VERA ~6 terminal tips + the phone ~4 a day,
  which the budget never counted). The budgeted starts alone: 2.5 on day 1
  rising to 5.8 (Broker) / 6.3 (Wolf).

**The fix** (Services/EventDirector rules 7-10; Config block "2026-10-05 —
PACING" at the end of ConfigLate):
1. Never twice in one day ("already today"), for every kind but
   `VARIETY.REPEATS` (the phone, VERA's three beats, the vended can — one
   mechanic each, not one event).
2. Rarely two days running: on its first ask of the day a kind that fired
   yesterday is allowed at 0.15, two days ago at 0.5, else it RESTS all day
   ("resting today"; a deferred ask of it drops at once). Memory is per
   server (dayKey), so it carries across runs.
3. `D:pick(poolKey, pool)` — a sliding shuffle bag: a member that had its
   turn weighs 0.05 until 75% of the rest of its pool has had one since.
   Fortune's blessing/curse rolls, its colour rolls, `triggerSide` (the
   phone's payoff) and the market's `Events:_pickWeighted` all pick here.
   Bypassed (tests) / unwired: a plain weighted pick.
4. Volume: `BUDGET` {2,2} {2,3} {3,3} {3,4} {3,4} {4,5} {4,5} (was 2-3 ...
   5-7). New `SOFT_BUDGET` {2-3 ... 4-5} for the daily auto-rolls (SOFT:
   sneeze, reply all, money pile, assemble shot — still hold the floor and
   keep the 25 s GAP) and the ambient pop-ups (the phone; VERA pays once a
   day for all three beats, `SOFT_ONCE`), `SOFT_GAP` 20 s between two
   ambient soft pops. VERA tips on half the days (`VARIETY.DAY_CHANCE`).
   Lowered coins (appended overrides): sneeze 0.6→0.35, money pile
   0.45→0.3, reply all 0.5→0.3, drills .22/.28/.28→.14/.18/.18, phone gap
   45-80→70-115 s. GAP 25 / GAP_DAY1 40, quiet windows, bad moments, pace,
   bypass, dev panel — unchanged.
5. RNG: `EventDirector.seeded(name)` = Random(clock µs XOR hash(name) XOR
   counter); Fortune, Events, Bodies, DeskCalls, Mechanics, Spectacle,
   Pranks, SetPieces (Office comedy/drills) and the director use it.

**Before → after** (the sim, 40 seeds x 7 days; "fires" = every non-forced
start that is not the phone/VERA; "everything" adds every ambient pop-up)
| | before | after |
|---|---|---|
| everything / day, Broker 2p (d1 → d7) | 13.1 14.7 15.1 15.6 15.9 16.2 16.2 | 7.3 8.4 8.2 8.6 9.2 9.1 9.8 |
| everything / day, Broker solo | 10.0 10.7 11.1 11.5 11.9 12.2 12.3 | 5.8 7.0 7.5 7.5 8.2 8.5 8.9 |
| ambient pops / day, Broker 2p | ~10 | ~4 |
| budgeted (main) starts d1 / d7, Broker | 2.52 / 4.80 | 2.00 / 3.65 |
| fires / day, Broker 2p (d1 → d7) | 2.5 4.4 4.9 5.2 5.5 5.8 5.8 | 2.4 4.0 3.7 4.2 4.3 4.3 5.0 |
| same event on consecutive days, per 100 fires | 24 (Broker 2p), 11-15 solo | 1-2 |
| same event twice in one day (40 runs) | 1-7 | 0 (a rule now) |
| top single event share of all fires | MORNING_DEBRIEF 17.6%, SNEEZE 7.4%, REPLY_ALL 6.8% | MORNING_DEBRIEF 10.9%, MONEY_PILE 4.9%, REPLY_ALL 4.3% |
| worst single run, top event share | 20.7% | 15.4% |
| events offered but never fired (60 runs) | — | none |

**Tests**: `EventDirector` suite now 7: + "variety + volume" (3 difficulties
x 20 seeds x 1 and 2 players: no rule breaks incl. never-twice-a-day and the
soft budget, no event over 20% of any run, ≤ 5 consecutive-day repeats per
100 fires, day 1 ≤ 3 starts, ≤ 11 things a day, every offered event fires
somewhere in the 60 runs) and "rules: already today, rest after yesterday,
the shuffle bag, the soft budget"; two old rule tests re-pointed (REPLY_ALL
is soft and once-a-day now). Under lune (the suite's own code with a stubbed
runner): 6/6 non-live tests pass. **Studio (run by the lead, 2026-10-05):**
"EventDirector | Bathroom | Pranks | Mechanics | OfficeComedy | OfficeDrills |
Spectacle | Bodies | Config | Sounds" = **109 / 110** (929.7 s); the one fail
was Spectacle "real bodies" (a stale SeatPart re-reported by the client after
the body was moved). SeatSafe now watches 1.5 s after every stand-up and clears
a stale SeatPart (never a deliberate re-sit), and the test waits up to 1.5 s
for the seat to clear (it still proves out of the chair, held, moved to the
shot). Every SeatSafe user re-run: "Spectacle | Bodies | Passes | OfficeDrills
| Heat | StuntsFlex | Bathroom" = **62 / 62** (719 s).

**Known / left**: the morning debrief is still the most common single event
(~10%): it is a consequence of yesterday, not a roll. On a resting day
Spectacle's assemble check and VERA's tick still ask every 0.5 s (refused
"resting today", logged once, not counted as a refusal). The main budget is
now demand-limited late in a run (d7 Broker 3.65 of 4-5): Fortune's 1.2/day
roll often waits out its 75 s; raise `FORTUNE.PER_DAY` if days 5-7 feel thin.

## 2026-10-05 — the PLAYTEST tab

The owner asked for one tab that is exactly her playtest checklist. The NEW
tab is now **PLAYTEST**: first on the rail, and the panel opens on it.

- `Services/DevPanel.luau`: `GROUPS[1]` = "PLAYTEST"; `NEW_LIST` rebuilt as
  her eight sections in her order (0 SET UP, 1 CAMERA SHOTS, 2 ON YOUR AVATAR,
  3 THE NEW MODELS, 4 SOUND, 5 PACING, 6 SCREENS, 7 TWO PLAYERS). Every row is
  still an alias (`new.<i>` ids kept internally); the sub is WHAT TO LOOK FOR.
  The soundboard rows (length · where) are spliced into 4 · SOUND at a marker.
  Exposed as `DevPanel.PLAYTEST_LIST` for the test.
- Every requested row resolved; none dropped. Mapped names: SHOO -> `scene.shoo`,
  WIPE THE INK OFF -> `scene.tonerOff`, the chimp -> `scene.chimp`, the four
  passes -> `data.devWardrobe/devGoldFlex/devLoadout/devFloorBoss`, PACING ->
  `dir.report` (its sub carries "play days 1–3 with the panel closed"), CASH
  OUT -> `end.cashout`, ARREST / BAIL -> `heat.arrestGhost` / `heat.bail`.
- Removed from the tab (still in their home tabs): RAGDOLL, THE CRAWL, THE
  SNEEZE (AN NPC), WHAT I LOOKED LIKE WHEN, POLYESTER RALLY, COSTUME SEASON,
  the chant emotes + chant pass, the Robux shop rows, TAKE THE FOUR PASSES BACK,
  GERALD, THE CHIMP BACK (merged into THE CHIMP's sub), HANG THE PHOTOS, THE
  MONEY BELT, THE EDIT, the leaving-do / boat / pool / station rows, BUILD STAMP.
- `client/DevPanel.client.luau`: default tab "PLAYTEST"; rows marked `wrap`
  let the sub wrap and grow the row instead of truncating (in practice every
  sub fits one line at 1393x841 — Oswald is narrow; the longest is 404/426 px).
- New suite `Dev/Tests/DevPanel.luau` (2 tests): every row resolves; the tab
  is first, lists one row per entry, all `allowed`, all with a sub.

**Measured (Studio Play, Client 1393x841):** 90 rows (50 + 40 soundboard),
8 section headers in order, first tab PLAYTEST and active, no label/sub
overflow, smallest text 14.95 px. DevPanel suite 2/2. Ran the PACING row
through the real remote (report printed); LIQUIDATE ME outside trading is
refused "only during TRADING", as expected for trading-only rows.

## 2026-10-05 — verified together, final

**Full suite: 259 / 260 in one run (1904.8 s), then the one failure fixed
and every suite that touches it re-run: 62 / 62** (Spectacle, Bodies,
Passes, OfficeDrills, Heat, StuntsFlex, Bathroom; 675.6 s). Broke Street,
Play, one player, after a resync (Studio = repo: 145 scripts, Config split
into Config 159 KB + ConfigLate 44 KB). Nothing published.

What the final pass fixed (most by the verify worker, finished by the lead):
- **SeatSafe** (`Services/SeatSafe.luau`): the one way the server stands a
  player up. Every stand-up goes through it (Spectacle borrow, Bodies,
  ArrestStaging, OfficeDrills, StuntsFlex, StuntsSpectacle, SetPieces,
  DevPanel, Passes). Measured: `Sit = false` clears a seat in one frame;
  destroying the weld right after a sit left `hum.SeatPart` stuck (1 in 2);
  `Sit = false` on the same frame as the sit is overridden by the client;
  `Sit` true-then-false clears a stale SeatPart.
- **The last failure** (Spectacle "real bodies": "photo: still in the
  chair"): the teardown logged "STALE SeatPart (no occupant)". The client
  re-reported the seat a beat after the server saw it empty. SeatSafe now
  clears a stale SeatPart inside its loop (true-then-false, not `Sit = false`)
  and watches a 0.35 s settle window after the seat empties. Re-run: passes.
- **TestRunner** resets the player and seats after every test and logs each
  fix to `report.resetLog`. The full run logged 2 (the stale SeatPart above,
  and "left seated" after the framing test) — no other leaks.
- **Chimp band**: out-and-back spurs stripped from the route, sharp
  turn-backs count as folds, 16 route variants; passed in the full run.
- **Memes "long and narrow"**: scales must come back exactly; the height
  tolerance went 0.05 -> 0.15 because idle breathing moves a standing body
  6.20-6.28 (the restore itself was always exact).
- `t.sitIn` (really seated: SeatPart, Occupant and weld agree);
  `chairSeat()` skips Disabled seats.

**THE PLACE MUST BE SAVED** (File -> Save to Roblox, not Publish): Blender
batches 14 and 16 and today's corner desk exist only in the open session.

---

## 2026-10-05 — Blender: the corner desk, the party, the old stunts

21 more props modelled in Blender (`assets/blender/props/batch16.py`,
previews in `assets/preview/`), bundled as ONE upload: **asset
77204388447064** (`assets/export/Batch16/_BrokeStreet_Batch16.fbx`,
`assets/uploaded.json`), imported into Broke Street's
`ServerStorage.PropLibrary` on 2026-10-05 ~06:58 (LoadAsset in Edit + the
import logic; `assets/import_props.luau` has the batch 16 prefixes and
`_BrokeStreet_Batch16` in IMPORT_NAMES; PropColors regenerated, 0 missed).
Same import note as batches 12-14: no baked rotation, X mirrored, so every
hook goes through `PropMesh.clone/attach` with a reference part. Every
Parts builder still runs: its parts are the fallback and, where they carry
collisions / a Seat / a prompt / a light / a SurfaceGui / a name a test
reads, the invisible host (attribute `BSMeshHost`).

**The place is NOT saved: batch 16 (like batch 14) exists only in the open
Studio session until someone does File > Save to Roblox.**

Done (prop -> where it is wired):
- ✅ THE FLOOR BOSS corner desk — `FBD_MeshDesk` (walnut top, leather pad
  with gold tooling, brass edge, pedestals with drawer fronts and brass
  pulls, raised panels on the room side, modesty panel), `FBD_MeshChair`
  (tufted navy wing-back, brass five-star base, casters), `FBD_MeshMonitor`
  (bezel with a gold line, back housing, neck, foot, turned 20 deg to the
  chair), `FBD_MeshLamp` (banker's lamp, navy shade, lit bulb). New
  `CornerDesk.dress(model)`: clones them into the desk's frame (from
  FBD_Top), hides the Parts they cover and marks those hosts `BSNoGild`.
  `build()` calls it; `Passes:_bindDesk` calls it too, for a desk saved in
  the place. The plaque, the RESERVED wedge, the screen, keyboard and phone
  stay visible Parts. Gold for the Floor Boss: `Passes.gild` lands on the 27
  mesh parts (the bulb is `BSNoGild`); measured gild then ungild on all 28
  mesh parts: 0 colour / material / reflectance mismatches.
- ✅ THE LEAVING DO — `LVD_MeshTable` (round table, navy drape with folds,
  gold hem and swags), `LVD_MeshCake` (two tiers, piping, drips, gold bands
  and board, three striped candles, Neon flames; the PointLight stays on the
  hidden LVD_Flame), `LVD_MeshBanner` (navy cloth, gold piping, navy/gold
  bunting, grommets, cords) attached to LVD_Banner, which goes invisible and
  keeps drawing its GOOD LUCK SurfaceGuis. `SetPiecesParty`.
- ✅ THE JET SET cabin `JET_MeshCabin` (plinth, carpet, curved fuselage wall
  with three oval windows and blinds, veneer dado, ceiling glow strip, two
  club seats, burl table, champagne flute, the softbox on its stand aimed at
  the seats). JET_Plywood (the SET 4B stencil) stays a visible Part; the mesh
  scales with the set (ScaleTo). `Stunts.luau` buildJetCabin.
- ✅ THE BOXES bag `BAG_MeshBag` (gusseted body recoloured per bag, folded
  top, rope handles in the bag's ink, tissue, gold Foil band; every other
  bag turned 180 so the tissue differs). BAG_Body stays (invisible) for
  LOOK INSIDE.
- ✅ THE LUNCH `LUN_Cloche` (silver dome, loop handle, folded napkin,
  cutlery). Rim and Plate stay Parts (the test measures them).
- ✅ THE RENTAL cover `COV_MeshSheet` (rounded shoulders, wavy hem, fitted
  to the car with PropMesh.fit) and `COV_MeshBow` (loops, knot, tails, x1.4).
  The cover's two fade loops now skip `BSMeshHost` parts, so the hidden
  Parts sheet and bows never reappear.
- ✅ THE COURSE ring light `CRS_MeshRingLight` (Neon ring, housing, phone in
  the middle, yoke, stand, tripod feet); CRS_Ring x16, CRS_RingHub (keeps the
  SurfaceLight) and CRS_LightPole hidden.
- ✅ the JET SET photographer's camera `DSL_Camera` (a DSLR) welded over
  STN_Camera, which keeps the flash.
- ✅ Wardrobe desk cosmetics `WRD_DESK_BULL` (charging gold bull on navy
  marble), `WRD_TROPHY`, `WRD_SUPERCAR` (the toy car in the far-too-big
  glass case, ratio kept), `WRD_MODEL_YACHT`, `WRD_SAFE` (open shell, empty
  shelf, the door swung 150 deg with dial, spoke handle and bolts),
  `WRD_OWN_ICE_BUCKET`, `WRD_FERN` (browning tips). `Wardrobe:_buildTemplates`
  uses `meshProp(id)` (the mesh, bottom-centre on the origin, closed by the
  same `finish`) and the Parts builder when PropLibrary has no `WRD_<id>`.

Measured in Play (2026-10-05 ~07:00): every reference part on its Parts
twin to 0.01 — FBD_DK_Top (44, 3.07, -40.5) = FBD_Top; FBD_CH_Seat =
FBD_Seat (44, 1.75, -45.1); FBD_MN_Bezel = FBD_MonBezel, and the neck sits
at the expected local (0, -0.8, 0.3) of the turned host (the 20 deg is the
right way round); FBD_LP_Base = FBD_LampBase (the X mirror is handled).
Group bounds, mesh vs hosts: desk 10.10 x 3.22 x 5.43 vs 10.10 x 3.20 x
5.43; chair 3.00 x 5.42 x 2.79 vs 3.00 x 5.19 x 2.80; monitor 2.30 x 2.21 x
1.13 vs 2.30 x 2.15 x 1.16; lamp 1.26 x 1.18 x 0.75 vs 1.20 x 1.20 x 0.67.
Party: LVD_TB_Top centre y 2.66 (top surface 2.70 = TABLE_TOP); LVD_CK_Tier1
centre 2.97 = LVD_Cake1; the banner cloth centred on LVD_Banner, 9.00 x
1.30. Jet at scale 1.45: JET_M_Base = JET_Base (position and size). Bag
body = BAG_Body (1.30 x 1.50 x 0.60, colour copied). Ring glow =
CRS_RingHub. Cover sheet = COV_Sheet exactly (8.22 x 6.59 x 18.49 on the
SUV), bow knot 0.39 over the sheet top. Wardrobe: all seven templates are
meshes, base at y 0 like the Parts ones.
**Tests:** Passes 8/8 (the corner-desk test now reads the visible top,
`FBD_DK_Top`, when the mesh is on), LeavingDo 6/6, Stunts 16/16 (jet set,
rental, boxes, course, lunch, the wardrobe accessory test), World 9/9.
**Unverified:** how any of it looks in game (no screen_capture; Blender
previews only); the Wardrobe meshes were checked as templates, not seen on
a desk.

Not done (still Parts, lower value): the corner desk's keyboard and phone
(PropLibrary has older keyboard / desk-phone meshes that could be cloned);
the course's table, title board and tent card; the jet set's JET_Post
phone; the car cover's gold ribbons (flat Parts across the sheet's top);
Wardrobe desk props WATCH_TRAY, GOLD_KEYBOARD, SECOND_PHONE, OWN_HUMIDOR,
AWARD_WALL, PUTTING_GREEN; every WORN Wardrobe item (SHADES, SLICKBACK,
THE_ICE, SUSPENDERS, NAMEPLATE_BRASS, SUIT_CREAM: body-fitted accessories,
left alone). STN_DiscoBall is already the DSC_DiscoBall mesh.

## 2026-10-04 — L2: world fixes and flaky tests

OPEN_ITEMS B6-B13, B15, B20, B24, B25. Never published. **Tests (Broke Street, 2026-10-05 02:16-07:05, after resyncs):**
Mechanics 12/12 (three runs), OfficeDrills 11/11, Memes 14/14, Bodies 9/9,
Spectacle 14/14, Bathroom 7/7 (each alone, latest code). The flaky three each
passed 3 times inside larger runs (Memes|Spectacle|Bodies 337 s,
Mechanics|Bodies|Memes 363 s). Seen ONLY in those combined runs and not in
L2's items (left for whoever owns them): "could not sit in the chair"
(Spectacle real bodies, Bodies ragdoll), Spectacle's two RUNNING-camera tests,
and Memes "long and narrow" (not long: 8.14) — character/chair state left by
an earlier suite; each passes in its suite alone.

### ✅ B6 Verity's ball never lands on a monitor or passes through a desk
`Services/MechanicsVera.luau`. Every hop is checked before she takes it:
`landOk` (only the floor she came in on, ±0.6, or a `DSK_Top`, and nothing
solid inside her sphere there) and `arcClear` (her sphere, r 0.86, overlap-
tested every 0.4 studs along the whole arc). A hop that fails is turned
(other headings, higher arcs) or dropped (she bobs a beat). Getting onto a
desk is planned (`_planSeat`): a clear patch of the top, a clear floor spot
just past the nearest FREE edge (all four tried — the front has the chair
and the player), and a clear arc from there; `seatOn` returns nil for a top
with no clear patch. Hopping down is checked the same way (`_hopDown`).
Two things measured on the way: (1) bounding boxes cannot be used — on every
trader desk the monitor/fan/phone/calculator BOXES cover the whole top (not
one 2-stud patch box-clear), so "inside her sphere" is a real-geometry ball
probe (`GetPartsInPart`) and the top is sampled every 0.3 studs (11 clear
seats per trader desk); (2) a straight line of hops met the glass side rooms
and bounced there for good, so the walk to the approach point follows a
PathfindingService path (computed off the Heartbeat, refreshed every 5 s).
Measured: 200 hops, 8 up onto desks, 0 bad landings, 0 arcs through parts;
the visit test sat on the player's desk at (-1.97, -1.76) of the top.
New Mechanics test: 200 hops planned by her own code on the real map, each
checked independently (ray under the landing, overlap there, a spherecast
along every arc segment). Also removed the main vera test's dead sign
checks (they read an undefined `sign` every frame).

### ✅ B7 the ASSEMBLE orbit pulls in at walls and desks
`shared/ShotFraming.clearOrbit` (+ `orbitParams`: BrokeStreet_Map only,
RespectCanCollide): a 0.45 sphere from the group's chest-height centre to the
lens; on a hit the lens comes to just inside it (never behind it).
`client/Spectacle.client.luau` applies it every frame — in at once, back out
eased (no pop). Spectacle test: 8 stand-ins near the east wall, every 15° at
both heights: every blocked line pulled in, no lens behind or inside a part.
The client render step itself cannot be measured through the MCP.

### ✅ B8 GLOW UP shades: lens plane ≤ 0.25 in front of the eye line
`shared/HeadFit.shades`: the eye line is the head's own front (no
accessories) at the lens centres; `HeadFit.MAX_PROUD = 0.25` clamps the
lens plane. A long snout now pokes through under the bridge. Memes test: a
new long-snout stand-in (must clamp) beside plain/big/furry; the frame check
across the front uses the bare head.

### ✅ B9 both firefighter helmets fitted with HeadFit (+ the Blender helmet)
New `HeadFit.helmet`: a half-ellipsoid dome whose rim is on the measured
outline above the brow, every direction inside it by 0.03, tall enough that
higher rings stay inside; a brim longer at the back. When the PropLibrary has
`FIR_HelmetMesh` (batch 13) it is scaled to that dome and welded to the head,
recoloured (C2 yellow / THE BURN red); the Parts dome/brim stay as invisible
carriers (they are the measurement). `OfficeDrills._dressFirefighter`
(FIR_Helmet; shield Parts only without the mesh) and `StuntsSpectacle`'s
fallback (FF_Helmet, exposed as `Stunts._ffDressFallback` for the test). Old
box-sized helmets kept as the fallback if the fit errors. OfficeDrills
test: both kits on a template clone, gap ≤ 0.05 all round, nothing poking
through, mesh dome = carrier when the mesh exists; the carrying firefighter
is checked too.
Measured on the firefighter template: rim 0.34 up the head, dome 1.24 x 0.80 x
1.24, gap 0.045-0.048 all round, mesh dome -0.62..0.62 on both axes.

### ✅ B10 flaky "the cuffs go on": the player was outside the officer's grid
Real cause, logged (the officer now records his route and why he stopped):
the Mechanics suite leaves the player at the west desk, x -40, and
SetPieces' nav grid (`ROAM`) stops at x -30, so `_standOff` found "no path",
the officer gave up 43.8 studs away and the test timed out. Fix:
`SetPieces:_nav(width, bounds?)` + `_roamWith(p)` (ROAM grown to take in the
target, nil when it is inside ROAM already); the cuffs and `_visitorLeave`
plan on it. Test unchanged in what it proves; on a miss it now logs the
victim, the officer, his route and the reason.

### ✅ B11 flaky "the sneeze flips the desk": the bin's throw could be < 1 stud
Real cause: not a previous test. `TRC_Bin` already stands on the floor beside
the desk (measured from x 14.10 with the desk centre at 20.00, half-width 5),
and the random reach (desk half + unit half + 0.4..2.6) could land it within a
stud of where it stood. `Bodies:_flipDesk` now throws every unit at least its
half-width + 1.2 further out than it was. Measured: TRC_Bin moved 1.97. The
assertion (> 1 stud) is unchanged; the test logs each unit's start and move.

### ✅ B12 THINGS TO SAY mentor faces the interns' real centroid
`SetPiecesMemes`: after arriving he keeps turning to the centroid of the
interns actually there (every 0.15 s, until he packs up), with AutoRotate
off. Test bar 0.7 → 0.9, measured from his pivot (the bounding-box centre
is pulled sideways by his gesturing arm).
Measured mid-show: the old fixed facing was -0.82..1.00 while the interns
walked in; now 1.00 once they stand (the test waits for them to stop).

### ✅ B13 toilet newspaper pages 2-3
`Main.server.luau`: the provider passes the paper's count through. Bathroom
test: 12 fake wire records, the paper asks for 9 and prints 9.

### ✅ B15 quota board: three taller rows
`client/WallDisplays.client.luau`: DAY + market phase (now white: it is a
value) on row 1, QUOTA and BANK on row 2 in compact money ($1.23M), the bar,
the status row; the firm-name header is gone.
Measured in the Client (PPS 42, ~20 screen px per stud at 30 studs, 70° FOV,
841 px window): DAY 17.6, phase 15.7, QUOTA/BANK 16.7 (at $12.34M), status
15.3 px (TextBounds, worst-case strings: "QUOTA MET — BANK THE DAY",
"EXPANSION", "QUOTA $12.34M", "DAY 12"); the old layout measured 8-11 px
(OPEN_ITEMS B15). Every worst-case string fits its own box.

### ✅ B20 a joiner sees an emote already running
`MechanicsEmotes.live` + `liveFor()`; `Mechanics:_sendLiveEmotes` on
PlayerAdded re-sends each live drive packet with the time LEFT
(`rejoin = true`). Mechanics emote test calls it mid-emote and after stop.

### ✅ B24 the bathroom accusation is queued, not overwritten
`Fortune`: from 3 s before the accusation no random Fortune/colour roll
starts (local gate + an EventDirector blocker "accusation", which holds every
random scene); at its time it waits for any pending telegraph to land and the
last banner to have had 4.5 s (≤ 8 s); the hold lasts 4.5 s after it. Bathroom
test: a colour row telegraphed 0.6 s before the accusation lands first, the
accusation follows ≥ 4.2 s later, random rolls refused throughout.

### ✅ B25 stale text
Config comments only (no values): VOLATILITY_SCALE is NOT dead — the
terminal's candle-range estimate multiplies it — so the value stays and its
"one dial for the market" comment now says what it is; the STUNTS "DELIVERY
IS NOT BUILT" paragraph; the GRR toner/CAPTION comments (white-out; CAPTION
unused since P1). HANDOFF_SHOP_WARDROBE §3/§5 and HANDOFF_EVENTS_2 §3/§5 got a
dated STALE note pointing at OPEN_ITEMS.

**The 2026-10-04 owner calls that were only in Config** (Config tail):
- **VERA → VERITY**: every player-facing line says Verity (HELLO, MORNING,
  NAME_2, ARRIVE "It's me. It's Verity."); internal ids (Config.MECHANICS.VERA,
  UI/Vera, MechanicsVera) unchanged. **Her sign is removed** (the owner had it
  taken off); she says her name in a chat bubble as she arrives.
- **AUDIO_GAIN = { SFX = 1.3, MUSIC = 1.3 }** — "make everything a bit
  louder": multiplied on every sound's own volume (SoundBank, UI/Sfx) and the
  music (client/Audio). Open question for her: is 1.3 right (OPEN_ITEMS A8).
- **audiojoiner is a cash register**: `SOUND_USE.MONEY_BELT_LAST` — it rings
  up THE MONEY BELT's last stack (StuntsFlex); applepay stays on Robux
  purchases.

## 2026-10-04 — L1a: HUD, alerts, phone, menu

OPEN_ITEMS B2, B3, B4, B5, B14, B18, B19, B21, B22, D10, plus the phone's
withheld-source avatar. Client code only, plus one Bail test. Nothing
published. Every number below was measured in the Client datamodel with the
viewport at 1393x841. Studio's MCP runs in its own module cache, so probes
built their own copies of Alerts, BossBar, Phone, DeskShop, HUDPanel and Menu
on scratch ScreenGuis (same code) and read the live instances wherever that
was possible.

- **B2 boss bar vs event banner.** `UI/BossBar` gets `avoid(objs, skip)`.
  Mechanics.client hands it Alerts' `EventBanner` and `Slam`, and skips the
  check while the terminal is open (both sit under the terminal). While the
  bar is up, a 10 Hz placer drops it 6 px under the lowest visible obstacle
  that reaches into its home band. With nothing in the way it goes back to
  0.252. Everything is Scale. Banner and bar measured up together (screen px
  from the top):
  - 1393x841: home 211-321. A tall two-line banner at 218-370 puts the bar at
    375-484 (gap 5). Banner plus LIQUIDATED slam (249-389): bar at 396-506
    (gap 7). A short banner at 218-324: bar at 330-439. Cleared: back to
    211-321.
  - 1366x768: home 193-293. Tall banner 199-337: bar 343-443 (gap 6). Plus
    the slam 227-355: bar 361-461. Short banner 199-296: bar 302-401.
  - Worst case, the bar's bottom is at 0.60 of the screen height. It stays
    clear of the arrest strip (0.74) and the news stack (top at 563 px).
  - Bug found and fixed while measuring: AbsolutePosition in a full-bleed
    layer starts at -58 (the inset), so the target is now taken from the
    layer's own top. The first build of this undershot by 52 px.
- **B3 REPLY ALL toast.** While `BS_DevPanel.Canvas.Panel` is visible, the
  toast's layer is 201 (the panel is 200). Closed, it is 23 again.
  Measured: order 201 with the card visible at 995,26 376x218, then 23 after
  close. Smallest text 15 px.
- **B4 Alerts in Scale.** These are now Scale: the LIVE news card (stack,
  rows, LIVE badge, source, headline, the restack tween), the arrest strip
  and the centre slam. Each box is a fraction of the canvas height
  (RelativeYY), with Scale children. 1393x841: news card 429x82, LIVE 48x20
  at +12,+10, headline fits. The arrest strip is 672x67 and both lines fit.
  The same logical size as before.
  - **Left in offset, on purpose:** the event banner and the toast (their
    boxes are measured from the copy every time) and the phase card (the FBI
    boat shifts its rows). Converting them needs the text measurement redone
    in Scale on every resize.
  - Smallest Alerts text: 14.0 px at 1393x841 (the source chip). It is
    13.0 px at 1366x768, because Alerts' 900 canvas scales 16 logical px to
    13.65 there. That predates this pass, and the floor is set at 1393x841.
- **B5 phone face.** Three phone labels that were 15 px GothamSSm Regular are
  now GothamSSm Medium 16 (`BODY_FACE`, `BODY_PX`): the empty states, the
  MESSAGES/CALLS row body and the news post body. The peek strip and LATEST
  were legacy GothamBold over BODY; they are now GothamSSm Bold 16 (same
  weight, +1 px). Measured: a space adds 3.00 px in Regular 15 and 4.00 px
  in Medium 16 ("ii" is 8.0 in both). Across NEWS, MESSAGES, CALLS and home,
  there are 10 Medium/Bold labels and the smallest is 16 px. The one label
  with TextFits = false is the one-line peek ticker, which truncates AtEnd
  by design. Still Regular 14: the post handle (a DIM label, not in scope).
- **B14 HUD bar under QUOTA.** During TRADING the bar shows bank/quota, gold
  while short and green once met. Other phases keep the phase fill, and SHOP's
  is gold. Measured on a HUDPanel: 40k/100k gives 0.40 ACCENT, 120k/100k
  gives 1.00 UP, and SHOP gives the clock fill (0.20 of 75 s) in ACCENT.
- **B18 POST BAIL in the desk shop.** A red-edged row sits under the shop
  banner while somebody is in custody, and pushes the items down 75 px.
  `HUDPanel:bailView()` is now the one source for the HUD card and the row,
  and `HUDPanel:postBail()` is the one click path (HUD.client wires both).
  1393x841: the row is 1228x64. Labels are 15-19 px and all fit, including
  "THE FIRM CANNOT COVER IT". The person inside sees "A teammate has to post
  it." instead of the button. Cleared, the row hides and the items go back.
  New Bail test: "the cell outlives the bell, and bail posts during SHOP".
- **B19 phone avatar initial.** A real player's initial (and row name) now
  comes from `Names.forUser`, and is utf8-safe. NPC callers, "A" and news
  sources are unchanged. Measured initials: T, ?, B, A, Y.
- **Withheld source avatar (coordinator ask).** A source with "WITHHELD" in
  it, or one with no letter or digit, gets "?" in white on a dark disc
  (SHELL) with an EDGE hairline. Measured: 34x34, rgb(5,9,18), white ink,
  fits. A leading "@" or bracket is now skipped for the initial too.
- **B21 "A was right/wrong" toast.** Measured: the text is rgb(255,255,255),
  which is INK. `Alerts:toast` already maps DIM to INK. No change needed.
- **B22 MenuController.** The per-frame re-hide RenderStepped is gone.
  Hiding is now event-driven: once on freeze, then on DescendantAdded, on any
  write to a part's LocalTransparencyModifier, and on BS_InPreview changes.
  The orbit is the only RenderStepped left. Measured in the MENU role: 17/17
  parts hidden across five samples over 1.5 s. A late part gets LTM 1. A
  camera-style write of 0 to the head goes back to 1. With preview on, 0 are
  hidden; with preview off, 18/18 are.
- **D10 leaderboard avatars.** Each row has a headshot from
  GetUserThumbnailAsync (HeadShot 48), spawned and cached per userId for the
  session. A refresh reuses the cache straight away. 1393x841: a 29x29 disc
  at x+55 with the name at x+97.
- **Shared tooling fix: `tools/resync.luau`.** Config.luau is 202,099
  characters, and `.Source =` refuses anything at or over 200,000, so the
  resync stopped halfway at Config. It now falls back to
  `ScriptEditorService:UpdateSourceAsync` for big files.

Tests: Bail 4/4 (25.1 s), including the new one. No other suite covers
these client files. All touched files pass the syntax check.

## 2026-10-04 — L1b: the terminal

OPEN_ITEMS B16, B17, B23, D7, D8, D9. Nothing published, place not saved.
**Tests: Terminal 5/5 (new suite), Trade 6/6** — Broke Street, 2026-10-05,
after a resync (`same=143`). Client measured with `scratchpad/l1b_probe.luau`
through a new `BS_TerminalProbe` BindableFunction (a probe's `require` gets
its own cache, so `Terminal.get()` is nil there). Note for every UI probe:
**TextBounds is in REAL pixels** (30 → 31 under a 1.052 UIScale), so the
rendered size is TextBounds.Y / the font's line-height ratio.

New files: `shared/OrderMath.luau`, `client/UI/TerminalLayout.luau`,
`server/Dev/Tests/Terminal.luau`. Touched: `client/UI/Terminal.luau` (most),
`client/UI/MarketStore.luau` (ink), `client/WallDisplays.client.luau`
(symbol colour), `client/TradingTerminal.client.luau` (interface scale),
`server/Main.server.luau` (`stateFor` hoisted + `svc.stateFor`, awayUntil),
`shared/Config.luau` (appended block only).

### ✅ B16 — a ticker colour per asset
`Config.ASSETS[].uiColor` (appended block, read through `Config.assetInk`):
BTC orange, GOLD gold, OIL steel, BNN lemon, STONK cyan, AERO violet, DOGZ
pink, MOON azure, VOLT indigo, BRIK sand, BLDG putty, NRML lilac. None green
or red (hue/saturation checked), every pair CIE76 dE ≥ 25 (closest AERO /
VOLT 25.1), every one ≥ 5.9:1 on the terminal navy (VOLT lowest). Used by
the terminal rail, the desk monitors (both through `MarketStore.ink`, which
now takes `uiColor` and lifts only an asset without one) and the wall
ticker (was amber for all). The shady rows in the terminal rail keep their
sickly green on purpose (the unlisted skin).

### ✅ B17 — GETTING COFFEE
Server: every state push carries `awayUntil` (workspace server time, 0 when
at the desk — always sent, the client merges keys) and `awayMsg`. Client:
while it is in the future the chart and the order column go under a navy
cover with a gold-boxed GETTING COFFEE / BACK IN 0:12, LONG/SHORT, CLOSE and
CLOSE ALL are disabled, and the STAKE line reads GETTING COFFEE · 0:12. The
positions band stays visible and live — liquidations still happen.
Suite: `stateFor` shows ~12 s ahead after `sendAway(12)`, 0 / "" after release.

### ✅ D7 — the ORDER PREVIEW
Between leverage and LONG/SHORT: SIZE, EST. FILL, FEE, and a full-width
LIQ. LONG / LIQ. SHORT line with the price and the distance (red). It
follows the button under the mouse (LONG by default). All from
`shared/OrderMath`: friction, fill, fee and `liqMid = entry·(1 − side·T/lev)
/ (1 − side·f)` — the derivation is in the file. The suite opens real
positions on a real Trade (stub Bank and Market) and checks fill, fee on
close, the liquidation line (±1e-6) and the BOSS FIGHT top-up line.
The session panel lost a row to make room (NY SESSION and OPEN PROFIT share
a line; LAST TRADE keeps its gold box); the rail is 37% of the column.

### ✅ D8 — the RSE2 gaps
- Sparklines in every rail row: the last 24 closes + the live price, coloured
  by their own direction, dot on the live end, 2 Hz. Shady rows draw
  `ShadyTape.lie` of the minute, as the phone does.
- Metadata row: + OPEN (the price at the bell, which every % is measured from)
  and + SPREAD (bp, OrderMath.friction at zero size). Still no EPS / P/E.
- A VOL legend chip beside SMA: forming candle's volume, direction dot, and
  × really removes the volume strip (the plot grows).

### ✅ D9 — any window, any interface scale, a phone
The terminal is on a LOGICAL CANVAS now (`TerminalLayout`), like the Menu:
768 logical tall at 1366x768, growing by 55% of the extra height above that
(so a bigger screen gives the chart room rather than only bigger type),
floor 0.75, never narrower than 600 logical, top kept clear of Roblox's
topbar (GetGuiInset). The Settings INTERFACE SCALE multiplies it
(ProfileSync → `Terminal:setUserScale`). Three layouts:
WIDE (frame 05), COMPACT (short canvas: phone landscape, interface scale
above ~1.1 — no metadata row, no pinned focus card, no stake pips, the
preview shows the liquidation line only, and POSITIONS is a CHART |
POSITIONS toggle on the chart header that lays the real positions panel over
the plot; the tab carries the count and open profit and goes red near a
liquidation), NARROW (thin/portrait — chart over rail | order).
Measured in the Client (real terminal, `debugViewport` at each size, during a run):
```
window          mode     scale  texts  smallest  TextFits  panel overlaps
1393x841        wide     1.052   150   14.0 px   all       none
1366x768        wide     1.000   150   14.0      all       none
1920x1080       wide     1.223   150   14.0      all       none
1024x768        wide     1.000   150   14.0      all       none
1366x768 @1.5   compact  1.500   105   14.0      all       none
844x390 phone   compact  0.750   105   11.0 pt   all       none
667x375 phone   compact  0.750   105   11.0 pt   all       none
800x900         narrow   1.095   101   14.0      all       none
```
(The only "outside the shell" hits were rail rows scrolled past the
ScrollingFrame's clip — not visible.) Real window: wide, shell top 65 px
under a 58 px Studio topbar. Compact + POSITIONS: the two open positions'
rows at 18 px (12 pt on the phone), CLOSE 16, tab "POSITIONS 2  -$593".
Coffee (real `sendAway` 20 s): both covers up, GETTING COFFEE 42 px gold,
BACK IN 0:12 25 px white, STAKE line "GETTING COFFEE · 0:12", LONG / SHORT /
CLOSE ALL Active=false. Sparklines drawn on 12/12 rows (24 pieces each).
Preview live: SIZE $1.0K · EST. FILL 1045.83 · FEE $0.80 · LIQ. LONG 104.62
−89.99% (x1). Server-side suite table (TerminalLayout, 12 windows incl.
2560x1440 and a portrait phone at 9.1 pt) all pass.
Also fixed on the way: the header message could run under QUOTA at 1366 (it
was centred at 36–66% while QUOTA sat 478 px from the right); it now gets
exactly the space between the phase and the money.
`Terminal:debugViewport(Vector2, inset)` lays the real terminal out as if the
window were that size — that is how the probe measures without resizing Studio.

### ✅ B23 — measured
- GG SAY IT on the open terminal's chart: 242x62 px, kicker 14.0 px, SAY IT
  24 px, both fit; it sits over the bottom of the plot and the volume strip
  (y 363–425 against plot 247–375), above the coffee cover. Left as is.
- Menu shop cosmetic borders: measured clipped (outer stroke edge −1.2 px
  top/left). Added a 3 px UIPadding to `shopScroll` and `avail = contentW −
  12` (L1a had not); re-measured: left 2.1, top 2.1, right 978.3 of 980.4.
- The terminal at 1366x768 / interface scale / phone: table above.

### ⚪ Open
- 🟡 Nobody has LOOKED at it (measured only): the new preview block, the
  sparklines, the GETTING COFFEE card, the compact toggle.
- 🟡 On touch there is no hover, so the preview always shows the LONG side.
- 🟡 Wide at exactly 1366x768 still gives the candles 112 logical px: the
  positions band (266) is text and keeps its height. Bigger windows now give
  the extra room to the chart (1080p: 228).
- ⚪ Phones render 11–13 pt (canvas floor 0.75, like the Menu).
- ⚪ ShopKit (desk shop) at a narrow window was not re-measured.

## 2026-10-04 — Blender batch 14+: the rest

The last October Parts placeholders, modelled in Blender
(`assets/blender/props/batch14.py` — 15 props — and `batch15.py` — the chimp's
suit), bundled as ONE upload: **asset 121339334142227**
(`assets/export/Batch14/_BrokeStreet_Batch14.fbx`, `assets/uploaded.json`),
imported into Broke Street's `ServerStorage.PropLibrary` on 2026-10-05 ~02:35
(LoadAsset in Edit + the import logic; `assets/import_props.luau` now has the
batch 14 prefixes and splits every `_BrokeStreet_Batch12/13/14` model it finds
in one run). Same import note as batch 12: no baked rotation, X mirrored —
every hook goes through `PropMesh.clone/attach` with a reference part. Every
builder keeps its Parts version as the fallback (the Parts stay as invisible
hosts: physics, SurfaceGuis, lights, emitters, test hooks).

**Studio does not save on its own.** Batches 12 and 13 were found intact in
PropLibrary after the reopen (the place had been saved with them); batch 14
exists only in the open session until someone does File → Save to Roblox.

Done (prop → where it is wired):
- ✅ storm cloud `SNP_StormCloud` (SNP_CloudCore on the Parts centre ball) — StuntsFlex snap
- ✅ snap platform `SNP_Platform` (welded to the moving disc; disc + ring hidden; the column stays Parts) — StuntsFlex
- ✅ rented-storm sign `RSS_Sign` (gold frame, pole, base, rental tag; words stay on the invisible board) — StuntsFlex
- ✅ gold lapels `LAP_Lapels` (shirt V, collar, tie, shawl lapels in Foil, in the accessory Handle) — StuntsFlex
- ✅ ticker board `PMP_TickerBoard` (gold frame + glow lip, bolts, eye bolts, cables; board + SurfaceGuis unchanged) — StuntsFlex pump
- ✅ sweatband `SWB_Band` (terry, navy stripes) scaled to the ellipse through HeadFit.ring at the forehead, like the EZ crown; the fitted segments stay (invisible) so the fit test still reads them — StuntsFlex
- ✅ aerial ladder `BRN_Aerial` (bucket, rail, console, chevrons, truss ladder; rides in BRN_Ladder so its PivotTo moves it; beacons stay) — StuntsSpectacle
- ✅ balcony `BRN_Balcony` (deck, nosing, glass balustrade on posts, handrail, the ladder gap; Parts deck/rails/guards keep the collisions) — StuntsSpectacle
- ✅ tripod `PHO_TripodLegs` (pan head, column, telescoping legs, feet; stretched to the lens height) — Spectacle group photo
- ✅ HR glass room frame `HRM_Room` (posts, sills, rail, mullions, jambs, header, a frosted band, the table, the tissues; the glass, the door and the HUMAN RESOURCES sign stay Parts; firefighter untouched) — OfficeDrills
- ✅ lift car `LFT_Car` (panelled steel, gold trim, floor inlay, light well, doors + seam, handrail, button panel; lamp + indicator stay) — OfficeDrills
- ✅ the chimp's suit `CSU_ChimpSuit` — chimp.py's own torso and arms pushed out 0.05 along their normals (not scaled about the centre, which is what let fur through before), a shirt V and satin lapels ray-cast onto the chest, cuffs, buttons. The parts are renamed CHM_SuitJacket / CHM_SuitSleeves / CHM_SuitShirt so the tie placement and the tests are unchanged; the TIE_Tie prop stays. `SetPieces:_chimpSuit` (cloned meshes = fallback).
- ✅ toner ball `GRR_TonerBlob` — OfficeComedy GRR
- ✅ sneeze paper `SNZ_PaperSheet` (curled, printed lines, dog-ear; on each flung sheet) — Bodies
- ✅ ghost sheet `GHO_Sheet` (folds, wavy hem, eye holes; scaled to his height; the Parts sheet stays invisible, the test reads GHO_Cap) — SetPiecesMemes
- ✅ THE EDIT's screens `EDT_Screen` (black bezel, gold neon rim, back housing, on each panel) — StuntsMemes

Measured in Play (2026-10-05): HR mesh bounds 10.36 x 8.55 x 10.36 centred on
the Parts room (table mesh within 0.002 of the Parts table); lift car mesh
6.6 x 8.9 x 5.6, floor on the Parts floor exactly; balcony deck and aerial
floor on their Parts to 0.000; tripod head 0.5 under the camera, feet at y
0.000. **Tests:** StuntsFlex + OfficeDrills + Spectacle 29/30 (the one fail is
the L2-owned assemble-orbit framing). Second round 8/8: both chimp tests
(**the back check: 1259 rays hit him, 0 hit fur**; the jacket encloses the
torso by 0.049 on every side; tie 2.10..3.10 under the chin 3.11), spooky
season, THE EDIT, the sneeze, GRR MONDAYS, World's PropLibrary + batch 12
tests. A third run of snap / pump / sneeze logged every mesh in place (cloud
under the 12-stud ceiling, platform, sign, lapels, ticker, band, papers): 3/3.
After the tests the ghost's mesh was narrowed to 0.8 in X/Z (it was 2.47 wide
on a 2.7-tall intern) — that one-line change is not re-run.
**Unverified:** how any of it looks in game (no screen_capture) — Blender
previews in `assets/preview/`.

## 2026-10-04 — L3a: the four passes deliver

PASS_WARDROBE, PASS_GOLD_FLEX, PASS_LOADOUT and PASS_FLOOR_BOSS (OPEN_ITEMS
B26-B29) are built, and their `Config.PURCHASES.DELIVERS` lines are `true`
(Config tail, "L3a" block). Every id is still 0, so nothing is on sale until
she creates them (docs/notes/MONETIZATION_SETUP.md §2 has the names, prices and
the exact descriptions to paste). Publishing still on hold.

**Studio verification (2026-10-05, Play, resynced):** suite `Passes` 8/8,
`Purchases` 10/10, `Config` 13/13, `World` 9/9 (the station count is still
4). Boot log: "[Passes] built FBD_CornerDesk: 39 parts, centre (44.00, 2.70,
-42.00), size (13.00, 5.41, 10.50)", "[Wardrobe] 27 templates built" (the
four suits included), "watching 5 trader station(s)". Measured in the Client
at 1393x841 with the four grants: the new cards (THE WARDROBE, LOADOUTS) and
THE NAMEPLATE panel's smallest text is 15.0 px, nothing overflows; the shop
painted LOADOUT 1 as EMPTY / SAVE with SAVE OVER, The Smoking Jacket as
EQUIP, the nameplate panel visible; BSGoldFlex on the player and the
carried gun gold. The real profile was checked afterwards: plate "" and no
loadouts (nothing was written into it; the save path was only exercised
against the fake store). Not seen by eye: the face on flying notes (camera
frames cannot be measured through the MCP).

**Found on the way (the seat):** un-seating a client-owned Humanoid from the
server the same frame it sat, by destroying the SeatWeld, or by Disabling
the seat while it is occupied leaves the Humanoid's SeatPart stuck on that
seat, and Seat:Sit then refuses that player there until they respawn.
Measured: `hum.Sit = false` after the client has finished sitting clears
Occupant and SeatPart. Passes:_standUp does exactly that (0.3 s, Sit=false,
then disable for 1.2 s and move them beside the chair). Worth knowing for any
other "stand them up" code. Also: behind the menu the client anchors the
character, so nothing can be seated there; the desk test fires a local
LaunchRun first, as _CameraProbe does.

**Ownership, one API.** Everything asks Purchases: `ownsPassCached`
(non-yielding) or `ownsPass`. New in Purchases: `devGrantPass(plr, sku, on)`
(Studio-only, in memory, never saved, refused for the bundle because its
handler writes Cash items into the profile, and ignored on a live server even
if set); `addPassListener` (several things react to a pass landing);
`setQueryHandler` (extra PurchaseQuery actions: `plate.set`);
`passOwnsCosmetic` now answers for Robux-tier items by their `pass` field.
Nothing any of the four passes gives is written into `profile.cosmetics`,
so a refund or a dev grant leaves nothing behind.

**PASS_WARDROBE: four suits.** `Config.PASS_COSMETICS` (a list of its own:
Config.COSMETICS is the Cash tier and everything that reads it sells by
Cash): The Smoking Jacket (burgundy velvet), The Gold Lamé (gold, foil
lapels), The Silk Pyjamas (navy, white piping), The Velour Tracksuit
(purple, gold zip). Wardrobe builds them exactly like SUIT_NAVY (BodyColors
plus the lapel piece; `zip` and `lapelMat` are the only new spec fields).
Real Shirt/Pants still wait on A11. Save: `setPassOwnership` hook (Passes
sets it); `equip` / `equippedOf` accept a Robux suit only while its pass is
owned; it stays in `equipped` across sessions but is only WORN with the
pass; `buyCosmetic` and `grantCosmetics` can never reach one. Menu shop: a
THE WARDROBE section (BUY · R$ / NOT YET for non-owners, EQUIP / EQUIPPED
for owners, one suit at a time like the Cash suits).

**PASS_GOLD_FLEX: the finish and the face.** Services/Passes gilds every
MGN_MoneyGun the owner carries (Foil, Config.PASSES.GOLD, a faint glint; the
notes, bore and muzzle keep their colour; originals kept in attributes so
taking it off is exact) on spawn, on every backpack/character arrival and on
a grant. The Player attribute `BSGoldFlex` tells every client to print the
shooter's avatar headshot (rbxthumb AvatarHeadShot) in a portrait oval on
both faces of each note (client/Interact.client.luau: lazy SurfaceGuis on the
pooled notes, switched off when a note is recycled, so the cash counter's
notes never carry a face).

**PASS_LOADOUT: three full loadouts.** Save: a `loadouts` field (keys
"1".."3", string keys so a sparse array cannot break the DataStore round
trip), in `defaultProfile`, sanitised on load (every entry must name a real
item of that slot; junk dropped, never guessed), in **`_write`'s payload**
(the test checks every profile field is in the payload) and in `view`.
`saveLoadout` snapshots everything you have on in every slot; `wearLoadout`
replaces what you have on, skipping (and saying so) anything you no longer
own; both refuse without the pass (`setLoadoutGate`). `devReset` clears
them. Requests: `profile.saveLoadout` / `profile.wearLoadout` through Party,
like equip. Menu shop: LOADOUTS, three ShopKit cards (EMPTY: SAVE; SAVED:
WEAR, or EQUIPPED when it is what you have on; SAVE OVER bottom-left; the
note lists what is in it, in white).

**PASS_FLOOR_BOSS: the corner desk.** `Furnishings.FBD_CornerDesk`, in the
window corner on the hoop's side, top centred at (44, 3.07, -40.5), the same
top height and size as every DSK_Top, so Wardrobe's desk/shelf/floor spots
work on it (Wardrobe now binds it too). Measured free before placing (a
4-stud grid of GetPartBoundsInBox: x 28..48, z -44..-16 empty; the hoop is x
51..57 at 5.6 up; the sill face is z -48). Everything is named FBD_*, so the
desk flip, the sneeze, the interns' chairs, VERITY's landings and the World
test's station count leave it alone; the seat is a plain Seat (it does not
roll). **Built from code:** Services/CornerDesk builds it at boot whenever it
is missing (the first one, built in Edit, was lost when the place closed
unsaved); tools/build_corner_desk.luau runs the same builder in Edit if she
wants it in the file. Reserved: anyone without the pass who sits (or an NPC)
is stood up beside the chair, the seat off for 1.2 s. When an owner sits,
EVERYTHING at it turns gold (desk, chair, monitor but not the screen, phone,
lamp, the rug's border, and the owner's own desk props) and the wedge on the
desk and the plaque on its front carry their nameplate; at rest they say
RESERVED / THE CORNER DESK. Standing up puts every colour back exactly.

**The typed nameplate and moderation (A20, flagged for her).** Typed in the
menu shop (THE NAMEPLATE panel: the codes panel with other words, shown only
to owners; 20 characters). The server filters it with
TextService:FilterStringAsync(text, userId, PublicChat) and
GetNonChatStringForBroadcastAsync BEFORE storing (text the filter turns
entirely to hashes is refused, not stored) and AGAIN every time it goes on
the desk (cached per raw text, for that server only). If the filter errors
the desk shows the DisplayName, never the raw text. Rate-limited (3 s).
Stored raw in the profile's new `plate` field (also in `_write`). Typed
nothing: the desk says your DisplayName. A20 is still her call ("is it worth
its moderation surface"); this is the safe version of it.

**Description edits (Config, appended; MONETIZATION_SETUP §2 shows the old
text):** WARDROBE "…Stacks with the Cash suits." became "…Worn one at a
time, like the Cash suits." (the slot holds one suit); GOLD_FLEX "A gold
money gun, …" became "A gold finish for the money gun, …" (the gun is the
Cash item); LOADOUT "…at the desk." became "…in the shop." (the switcher is
in the menu shop). FLOOR_BOSS unchanged; its card note now says the
nameplate is filtered.

**Dev panel:** DATA: THE WARDROBE PASS / GOLD FLEX KIT / EXTRA LOADOUT SLOTS
/ THE FLOOR BOSS (FREE), TAKE THE FOUR PASSES BACK; STUNTS: SIT ME AT THE
CORNER DESK. All on the NEW tab under THE FOUR PASSES.

**Tests:** new suite `Passes` (8): rows; ownership gating (fake market, fake
Studio switch, live-server refusal); Save's Robux-suit gate (a bare Save);
loadouts and the nameplate field round-tripped through the real `_write`
and `_acquire` against a FAKE DataStore table (never Save.new, never a real
key); the nameplate filter (a fake filter: owner only, cooldown, refused text
never stored, a filter outage shows the DisplayName, plus one real
TextService call, logged); the gold gun gild/restore and BSGoldFlex; each
Robux suit on the body (Wardrobe:_applyWorn with an explicit map, nothing
equipped into the profile); the corner desk (clear of all furniture,
reserved, gold, nameplate, back to rest). `Purchases` updated: its "an id
but not built" row is now a fake sku (PASS_WARDROBE delivers).

**Files:** new Services/Passes.luau, Services/CornerDesk.luau,
Dev/Tests/Passes.luau, tools/build_corner_desk.luau; edited Purchases, Save,
Wardrobe, Main (one guarded block), DevPanel (NEW rows), Config (tail
block), client Interact.client, UI/Menu, UI/ShopKit (card `alt`, set's
`cap`, codesPanel `opts`, all optional, old callers unchanged),
MenuController.

**UI note:** the new shop pieces are ShopKit cards and the codes panel, so
they inherit ShopKit's offset-in-a-UIScale-canvas layout and its 14+ type
(the Scale rule loses to "reuse the real components" here; nothing new is
under TYPE.CHIPCAP 14, which is 15.5 px at 1393x841).

**Blender TODO:** the corner desk, its chair, monitor and lamp are Parts.

**For her eyes:** the suits on other avatars; the face on the notes at
distance; whether the corner desk reads as the boss's desk from the
stations; the gold gun's glint.

## 2026-10-04 — L3b: the leaving do, the FBI rigs, the stations, the pool

OPEN_ITEMS D5, D6, D13, D15, D16. Never published. New files:
`Services/SetPiecesParty.luau` (installed at the end of SetPieces, guarded),
`Services/Stations.luau` (installed at the end of Interactables, guarded),
`shared/BuildInfo.luau`, `shared/BuildStamp.luau` (generated), `tools/stamp.py`,
`Dev/Tests/LeavingDo.luau` (suite `LeavingDo`, 6 tests). Shared edits: Config
block `-- OCT3 LANE L3b`, Main block `OCT3 LANE L3b`, DevPanel NEW_LIST section
THE LEAVING DO AND THE BOAT (10 rows), Alerts' boat scene, syncserve.py.

**D5 THE LEAVING DO.** On the CASHOUT phase with `ending == "LEAVING_DO"` the
floor throws the party behind the card: the bull in its sunglasses
(`_bullGlasses`), a table with a two-tier cake and three candles, a navy banner
GOOD LUCK IN YOUR NEW ROLE (gold, both faces, a SurfaceGui, not a billboard),
the DSC_DiscoBall turning, `Stunts:_lightShow(... "party" ...)` lasers + spots
inside the party model and Stunts' client wash (`kind = "party"`), confetti from
the ceiling every 3.5 s, `Config.LEAVING_DO_SCENE.INTERNS` (6) interns in a
box-queried ring round the cake hopping on their own beats, and the air horn
once (`SOUND_USE.LEAVING_DO`). No top banner: the card is the announcement.
Lasts the phase's `timeLeft` (22 s); taken down on any other phase (LOBBY), at
`_clearStage` (the test runner's sweep), or on time. The EventDirector gets a
`note("LEAVING_DO")` (a forced start: an ending is not a roll; under the test
bypass it is granted unrecorded) and `done` at the end. Off switch:
`Config.LEAVING_DO_SCENE.ON = false`.

**D6 THE FBI AGENTS.** Two `NPC_Bodyguard` rigs (black suit, shades;
`SEC_Agent` if absent) posed WITHOUT physics: `solvePose` walks the rig's own
joints from the root (Motor6D/Weld C0·T = C1, AnimationConstraint attachments,
WeldConstraint offsets), with EmotePoses' calibrated angles — Agent1 points at
the lens, Agent2 has his arms folded. Anchored, scriptless, feet on y = 0, in
`ReplicatedStorage.SetPieceModels.BOT_FBIAgents`; published at boot and again
when NpcFactory finishes. Alerts stands them on the deck, 1 stud bow-ward of
the hull centre, facing the bow (so the three-quarter lens), scaled 0.85
(`Config.FBI_AGENTS.SCALE`), BEFORE the shot is framed so the framing includes
them. Deck height measured by raycast on BOT_FBIBoat: 0.99 over the hull centre
there (it rises 0.18/stud to the bow; the console starts ~0.5 studs aft).

**D13 THE STATIONS.** Decision (reversible): the cigar and the bottle are SOLD
(5,000 / 9,000), so a station LENDS: one per player per day
(`Config.STATIONS.PER_DAY`), tagged `BSBorrowed`, works exactly like the bought
one (`_owns` is true while you hold it), goes back at the bell. If you already
own one the station puts yours in your hand. Server ProximityPrompts (the pen's
pattern) on CGR_CigarBox ("TAKE A CIGAR · THE HUMIDOR") and CHM_IceBucket
("TAKE A BOTTLE · THE ICE BUCKET"), key **F** (the cash counter's E prompt sits
between them and prompts are OnePerButton), reach 8, hold 0.3.

**D15 THE POOL COSTUME.** POOL PARTY now watches its own water (the flood's
`BS_Water` parts: sheets as boxes, puddles/drips as discs): whoever's root is in
it gets `POOL` (sunglasses over what they wear) through `Pranks:wear(plr,
"POOL", "POOL_PARTY")`, until the bell — Pranks' stack restores the exact saved
description at the bell, on respawn and on leave. Once per player per flood.
Wired in Main (`setCostumeHandler`). `Config.POOL_COSTUME.ON = false` turns it off.

**D16 THE BUILD STAMP.** `tools/stamp.py` hashes every other `.luau` under
src/ (path + CR-stripped content, sha1, 8 hex) into `shared/BuildStamp.luau`.
`syncserve.py` rewrites it on every `/manifest` and every 3 s while running
(only when the hash moves), so the resync AND Rojo's live sync carry it, and
serves `/stamp` (the hash of the disk right now). At boot Main prints
`[Main] build <hash> · <date> · <n> files`, then in Studio asks
127.0.0.1:8777/stamp and prints CURRENT, or warns STALE BUILD (orange), or
UNKNOWN (why — e.g. HttpService off). Dev panel INFO · BUILD STAMP does the
same on demand. By hand: `python tools/stamp.py --check`.
**The running syncserve must be restarted to pick up the watcher and /stamp.**

**Dev panel** (no new tab): ENDINGS · THE LEAVING DO (THE PARTY ONLY), TAKE
THE PARTY DOWN, THE FBI AGENTS ON THE BOAT; PRANKS · THE POOL COSTUME; SCENES ·
THE BOSS'S DESK · TAKE A CIGAR / TAKE A BOTTLE; INFO · BUILD STAMP. All ten
also in the NEW tab section THE LEAVING DO AND THE BOAT (with CASH OUT,
HIGH-HEAT COLLAPSE and POOL PARTY).

**Tests (Studio Play, 2026-10-05):** `LeavingDo` **6/6**; with the suites of
touched files: Config 13/13, World 9/9, PenCoffee 7/7, Endings 5/5, Scenes
20/20. Syntax: all src OK. **Measured:** agents from NPC_Bodyguard, 38 parts;
Agent1's right hand in torso space (1.12, 0.48, -1.77) = pointing forward;
Agent2's hands (±0.15, -0.01, -0.65) = folded across the chest. Party at
(3, 0) with 6 interns, lights on, ball up, all gone after. In the real boat
card (a tainted Heat-70 collapse): agents' NDC x -0.05..0.14, y -0.18..0.65
(inside the frame), feet at y 1.85/1.88 on a deck predicted at 1.88. Boot
output: `[Main] build 5e6f5974 · 2026-10-05 02:52 · 142 files` then
`build check: UNKNOWN (HTTP requests are not enabled...)` — the localhost
check only answers when the place's HTTP is on; the printed hash is the stamp
to compare against `python tools/stamp.py --check`. syncserve was restarted
with the watcher (it now serves /stamp).

**Unverified:** whether the agents' layered suit renders on an anchored rig in
a ViewportFrame (screen_capture does not work; the parts are there).

**Blender TODOs:** the cake + candles, the party table, the GOOD LUCK banner.

---

## 2026-10-04 — Blender batch 12+: the placeholders

The October build's Parts placeholders, modelled in Blender
(`assets/blender/props/batch12.py`, `batch13.py`), uploaded through Open
Cloud (`assets/uploaded.json`), imported into Broke Street's
`ServerStorage.PropLibrary` (LoadAsset in Edit + the import logic; PROPS
table extended in `assets/import_props.luau`). New `shared/PropMesh.luau`:
`clone(name, ref, refAt)` puts a mesh in the Parts builder's frame (found
from a reference part), `attach(name, host, opts)` welds a mesh skin over a
Parts host that keeps its physics / SurfaceGuis / prompts. **Every builder
keeps its Parts version as the fallback** (no module, no PropLibrary entry,
or the client). Never published; the Studio place is not saved by this
work — imported in the open Broke Street session only (the GAME place still
needs batches 9-13).

**Import note:** these Open Cloud uploads came in with NO baked -90° X
rotation (Orientation 0,0,0; Size is on world axes) and with **X mirrored**
(Blender +X -> Roblox -X; Blender -Y -> Roblox -Z still holds). PropMesh
maps each part's own axes, so either way works; the bear's swinging arm is
found by position, not name, for that reason.

Done (asset id: batch 12 = 101305507484239, batch 13 = 81633293156405):
- ✅ VERA's ball `VER_Vera` (12) — yellow body + modelled face: VER_Eyes /
  VER_Smile (normal), VER_EyesWrong / VER_GrinWrong / VER_TeethWrong (wrong),
  blush cheeks. Welded over the invisible Ball `Body`; `_applyWrong` swaps
  the face meshes and sours the mesh. The SurfaceGui face is kept but
  disabled (its frames still change; the test reads them).
- ✅ raccoon `RCN_Raccoon` (12) — round body, thin legs, mask, ringed tail; Fabric.
- ✅ teddy bear `GRR_Bear` (12) — the right arm is the mesh welded to an
  invisible `GRR_BearArmR` carrier, so the swing / paw / phone code is unchanged.
- ✅ the phone `SPH_Phone` (12) — the bear's GRR_Phone and the SNAP interns' phones.
- ✅ EZ crown `EZC_Crown` (12) — scaled to the ellipse through the head's
  measured outline (worst gap 0.005 on the test avatar); EZ stays a
  SurfaceGui on an invisible Plate in front of the mesh shield. Mechanics
  crown test measures the mesh fit when `BSMesh` is set.
- ✅ cuffs `CUF_Cuff` (12) — band, ratchet teeth, hinge, lock box, keyhole, chain eye; on each hub.
- ✅ forklift `FLK_Forklift` (12) — carriage, forks and pallet move as the
  Parts did; the load stays a Part (resized to the bank).
- ✅ mango `MNG_Mango`, knife `MNG_Knife`, mango table `MNG_Table` (12) —
  the table is fitted to the desk height; its Parts stay as invisible colliders.
- ✅ expired energy drink `SNK_Can` (12) — welded over the vended snack (label SurfaceGui kept).
- ✅ WHITE-OUT bottle `WOB_WhiteOut` (12) — over the rolling Parts (words kept).
- ✅ sunglasses (12) — `SHD_Rim` round gold wire rims round each lens and an
  arched `SHD_Bridge`, scaled to HeadFit's measurements; the lenses and
  arms stay (fitted Parts).
- ✅ banknote stack with a paper band `BNK_NoteStack` (12) — fitted to every
  money-belt stack; PROP labels stay on the (invisible) stack.
- ✅ pumpkin `SPK_Pumpkin` (12) — ribs, curly stem, glowing carved face; the light stays.
- ✅ flipchart easel `TTS_Easel` (12) — legs, tray + markers, clamp, backing
  board, used pages; the page itself stays a Part with the SurfaceGui.
- ✅ tripod camera `PHO_Camera` (13) — the camcorder; the tripod legs are still Parts.
- ✅ gold picture frame `GAL_Frame` (13) — moulded gilt frame with corner rosettes over the bars.
- ✅ HR sticker `HRS_Sticker` (13) — scalloped gold rosette over the disc (words kept).
- 🟡 firefighter helmet `FIR_HelmetMesh` (13) — modelled and imported but
  NOT wired: another worker was rewriting `_dressFirefighter` (HeadFit.helmet)
  at the same time. Wire it in their fitted path when that settles.

Still Parts: the storm cloud + snap platform, the ticker board, the
sweatband, the fire ladder + bucket, the tripod's legs, the balcony +
railing, the HR glass room, the lift car, the chimp's suit (cloned/dyed
meshes), the rented-storm sign, the gold lapels, the toner ball, the
sneeze's paper, the ghost's sheet, THE EDIT's screen wall.

**Tests (Studio, 2026-10-04 ~21:15-21:35, one Play):** World 9/9 (new test:
all 17 batch-12 props present and landing in their builders' frames),
World + Mechanics + Memes 31/35; OfficeComedy + Bodies 16/17; Spectacle
+ StuntsFlex + OfficeDrills 29/30. Every test that builds one of these props
passed (raccoon on the desk, pumpkins, crown fit, shades x4 heads, mango +
table staging, GRR bear/phone/bottle, the crawl's can, the money belt, the
SNAP phones, the money pile, the HR sticker, the gallery/photo). The fails
are not these props: the two VERA desk-sit tests fail with the mesh removed
too (her hop planner never gets onto a desk: "1 on desk tops (0 up-hops)" in
a test that never builds her model); the cuffs never went on (the officer's
walk, being reworked as B10 — PropMesh.attach on a hub measured fine); the
mentor-faces test was tightened to 0.9 today (B12, dot 0.82); the sneeze's
TRC_Bin did not fall; the assemble-orbit framing hits the water cooler.
GRR's bear once photographed from 43.8 studs in the full run; re-run alone
3.50 with the mesh and 3.50 with Parts — a staging flake. VERA's mesh face
swap measured directly (normal eyes shown / wrong hidden, then swapped, the
mesh soured with the ball, follows her moves). **Unverified:** how any of it
looks in game (screen_capture does not work) — Blender previews in
`assets/preview/`.

## 2026-10-04 — the light show spreads; shady tickers finished

HANDOFF §2 items 6 and 7. **Tests: Stunts 16/16, Shady 4/4 (new suite),
News 3/3** — one run, Broke Street, 106 s, after the final resync
(`same=132 changed=[]`). Nothing published.

### ✅ THE ENTOURAGE gets a light show (an arrival, not a party)
`Stunts:_entourageShow`. Four lasers in a new `escort` palette (cool white,
ice blue) from a point 6.5 studs up and 5 behind you, fanned forward over the
floor you are walking into, plus one spot over your head — and they ride WITH
you: `_lightShow` gained `follow` (a BasePart; emitter and spots keep their
offset), `seconds` (the show destroys its own parts, never the stunt's) and
`enabled` / `_showEnabled`. On for `Config.STUNTS.ENTOURAGE.SHOW.SECONDS` (10),
then it is three men in suits again. Lives in its own `STN_EntourageShow_<name>`
model (BSOwner), so the bell and leaving take it.

### ✅ THE FOLLOWERS get one too, timed to the applause
Four lasers in a `feed` palette (notification red, link blue, screen white)
over the back row, aimed back at you, plus a spot. Lit for SHOW.SECONDS (12 —
the LARP song's length for this stunt) on arrival, then dark, then lit again
for every round of applause (CLAP_SECONDS) — bought engagement, lit like it.

### ✅ The wash is a PULSE
Both send `StuntEvent { kind = "party", tint = "escort" | "feed", pulse = true }`.
A pulse shows its wash for `seconds`, then puts back whatever long wash was on
(party / jet set / rental / storm) if it still has time left, else the room.
New rows `escort` and `feed` in client `WASHES`.

Measured (Server + Client datamodels):
```
entourage: 4 lit Beams on the emitter, emitter at (0, 6.5, 5) from the root
           0.4 s later (it follows), lasers sweep, show ran 4.02 s at SECONDS=4,
           spot gone with it, the 3 rigs still there; bell -> folder empty
client:    wash TintColor (222,232,255) Brightness -0.06 and 4 lasers lit, then
           no wash / 0 lasers once the show ended
followers: 4 lit on arrival, emitter 6.0 studs over the floor, 0 lit after
           SHOW.SECONDS, 4 lit (+ spot) for a Bank rise, 0 after the applause
party + followers on the client: tint (236,214,255) feed for the pulse, then
           back to the party's (255,196,220) — the pulse did not end the party
```

### ✅ Shady tickers: the three missing pieces (`shared/ShadyTape`)
**The list sparkline lies a little.** The phone MARKET list draws
`ShadyTape.lie(series, shade)` for BLDG / NRML: each point moved part-way to a
moving average, dips below the first-to-last chord part-filled, the start
lowered, every point capped at 25% of the range, the last point the real
price. The price and % beside it stay true. Honest tickers get the same table
back. `Config.SHADY.LIE`. 300 random minutes per shade: smoother 300/300,
rosier 300/300, mean lie 4.1% (BLDG) / 6.7% (NRML) of the range, worst 25%.

**A one-bar gap.** Designed so nothing that assumes a continuous series breaks:
a missing bar is NOT removed. It is a candle flagged `gap = true` that keeps its
slot and its real OHLC. The server rolls it in `Market:_pushCandles`
(`Config.SHADY.GAP_CHANCE` 1.2% / 2.5% per 3 s bar, never two running, never in
the warm-up), the join payload carries the flag, and live gaps go out on
MarketPhase as `{ gap = { i } }` (no `phase` field; MarketStore was its only
listener) — MarketStore flags its own newest closed bar for that asset. The
overlay (`Terminal`) and the desk monitors (`TerminalUI`) skip drawing a gap
bar (never the live one) and leave it out of the scale; x comes from the slot
index, so nothing shifts; the SMA reads its close straight through.
Measured on the client, NRML after two forced gaps: 147 closed bars with gaps
at 7, 79, 82, 102, 107, 132, 134; overlay 94 bars drawn in 100 slots, 6 empty
slots, each with its neighbours exactly two slot-widths apart (0.0200); SMA 20
drawn as 99 segments, value 3.72. Simulated 4000 bars: BLDG 44 (expected ~48),
NRML 98 (~100), every honest ticker 0, none consecutive, every push adds
exactly one bar. Dev panel MARKET → LOSE THE NEXT BAR (`Market:devGap`).

**[SOURCE WITHHELD].** `News:_withhold`, applied when a post is DECIDED, so the
feed, TV, toilet paper and the Insider Tip all agree: a headline that names
BLDG / NRML (id, full name, or moves one) goes out with source `WITHHELD`,
display `[SOURCE WITHHELD]`, no handle (white, no verified tick, never the
podium); the real voice stays server-side (`trueSource`). Nothing named them
before, so `Headlines` gained 6 signals and 5 noise posts about the two
(written in LCT / TRAMP / MEMES voices, never seen in them). 11 detected, 0
false alarms in the other 246.

No new UI elements, so no new text sizes; the one visible copy is the phone's
`[SOURCE WITHHELD]` at the existing 16 px name size, white.

### ⚪ Open / for her eyes
- The lasers and washes are measured, not seen. The followers' lasers firing
  on each applause may be too much on a good day (every Bank rise); if so,
  gate the re-fire on a minimum gap.
- A withheld post's avatar circle shows "[" (first character of the display).

## 2026-10-04 — still running after the bell

The owner: "I am still running for some reason when the things end." (The
screenshot with the QUOTA MISSED card was not in the shared images folder;
fixed from the description and measurements.)

**Cause (measured in Studio, Client datamodel, the character running via
Humanoid:Move, THE GROUP PHOTO at the bell):** while the photo held her,
root Anchored = true, Humanoid state Running, MoveDirection (0.02, 0, 1.00),
RunAnim weight 1.00 at speed 1.02, for the whole hold. Every beat that holds
a body (photo, assemble shot, lift, arrest, stunt platforms, HR, the menu)
anchors the root and/or sets WalkSpeed 0, but nobody told the player's own
client: its ControlModule kept feeding her keys into the Humanoid, and an
anchored Humanoid stops stepping its state machine, so the default Animate
never got the Running(0) that switches to idle. She was let go correctly
afterwards (measured: idle again 4 s after release), so this was "a statue
mid-stride for the settlement card", not a permanent lock.

**Fix — `src/client/BodyHold.client.luau` (new), one watcher for every
beat:** the body is HELD while the root is anchored, WalkSpeed is 0 (not
sitting) or PlatformStand. Going in: the ControlModule is disabled (it
zeroes Move itself), Move zeroed, Jump cleared; if one of Animate's walk /
run / jump / fall / climb / swim tracks is still playing (and the body is not
limp), Animate's tracks fade out and Animate is restarted — the only way
to make it forget "walk is current" (just stopping the run track would make
her slide when she moves again); an anchored body caught mid-jump goes back to
Running. Coming out: controls back on (only if BodyHold took them).
Server poses (PoseTag, Motor6D C0) are not Animate tracks and are untouched.
Two things found on the way: this place runs the 2025 PlayerModule
(`StarterPlayer.PlayerModule`, no `:GetControls()`, nothing in
PlayerScripts) — BodyHold requires its `ControlModule` singleton directly,
with the classic layout as the first try; and a starting Animate stops EVERY
track on the Animator, including the engine's face "mood" track, which
nothing replays (blank face for the rest of the life) — BodyHold plays it
again 0.25 s after the restart.

**Standing at settlement:** measured — seated at the bell, the photo puts
her back in the same chair and her own client is Seated with SitAnim playing.
If she was standing/running at the bell she is put back standing where she
was (by design: "exactly where they were"). During the 4.2 s photo she stands
in the lobby, which is what the card is over.

**Measurements (Spectacle test, client probe):** running: locoWeight 1.00,
moveMag 1.00. The photo 0.6 s and 1.8 s in: held, controls off, moveMag 0.00,
locoWeight 0.00, tracks idle + mood. After: controls on, moveMag 1.00, run
1.00. Assemble shot: same (0.00 held, 0.73 walking after). Lift ride: anchored,
ws 0, controls off, moveMag 0.00, locoWeight 0.00; 1.5 s after: walk 0.93.
Seated photo: Seated, SitAnim 1.00, controls on.

**Probe/test:** `shared/CameraBeat` probe state now reports the body
(moveMag, humState, sit, locoWeight, tracks, bodyHeld, controlsOff,
animateRestarts) and its fake "W key" respects the hold like the real
ControlModule; `_CameraProbe.still / .free`. New Spectacle test "the bell
while RUNNING …" (real TRADING → SETTLEMENT bell, then the assemble, then a
seated photo); the OfficeDrills lift-while-running test asserts still/free.
Spectacle 13/13, OfficeDrills 10/10, Bodies 9/9 in Studio.

Not measured one by one (covered by the same watcher, not separately tested):
the arrest, the stunt platforms (StuntsFlex / StuntsSpectacle / StuntsMemes
WalkSpeed 0), the HR room, the menu freeze.

## 2026-10-04 — the sounds go in

The owner's uploads (all group-owned) are one named bank:
`Config.SOUND_BANK` (id, length, trim, volume, fade, loop, gap, pitchVar,
range, `where`) and `Config.SOUND_USE` (moment -> sound, or false), played
by the new `shared/SoundBank.luau` from server and client. Wiring table:
`docs/notes/PROMO_AND_SOUNDS.md` "Wired sounds". Never published.

**Loaded or not (re-checked 2026-10-04, Edit and Play):** rihanna-rude-boy,
elevator-music and typing still FAIL to load (AssetFetchStatus.Failure,
TimeLength 0). They are on the soundboard, unwired
(`SOUND_USE.ELEVATOR_RIDE` / `FACEPLATE_TYPING` = false; the code for both
is in place). Added mid-task and measured: chest-thump 14.81 s, gg-ez
7.20 s, corporate-lofi 108.98 s, woofWoof 106.94 s.

**Measured, not guessed:** every sound's loudness envelope was sampled
(PlaybackLoudness, 10-30 Hz, on the Client) to place the trims and peaks.
That is where these come from (each one the owner can change in Config):
- THE SNEEZE's blast: bursts at 0.33 s, 0.85 s (the loudest) and 1.77 s.
  `BODIES.SNEEZE.PEAK` = **0.85**, not the suggested 1.2 (nothing happens
  at 1.2: loudness 2). Try 1.75 if the ACHOO is the third burst. The
  wind-up leans are stretched to fit (no sound: the old 1 s wind-up).
- the desk phone's file is one ring (0.1-1.9 s) then 2.7 s of silence:
  trimmed to 0-2.1 so "twice" is ring-ring, then RING_PAUSE.
- get-another-mango: the line is 0.2-0.9 s; two short bursts at 3.7-4.4 s
  are cut (0-1.2). The bubble shows 0.15 s after the sound starts.
- crowd-laughter is ~3.4 s of laughing: 3 plays at 0, 3.2, 7.0 s cover
  most of the 12 s laugh (not stacked on top of each other).
- drumroll: 3.4-8.9 s (the loud roll and the crash at 7.5), not 0-5 (the
  first 3 s are a quiet build).
- roblox-death: the "oof" is at 0.6 s; trimmed to start at 0.45.
- fairy-dust: the sparkle is over by 2.2 s; 0-3 with a fade.
- siren-whorn: 1.5-7.5 (the approach and the loud part).
- ouch-oof is four ouches; 0-1.6 keeps the first two.
- forklift is a reversing beeper; it loops while the forklift moves.
- chest-thump is a 14.8 s thump-hum clip, not one thump: played ONCE per
  chant (cut to MENTOR_SECONDS 14) and under the CHEST THUMP emote (cut to
  EMOTE_SECONDS 5). The per-beat thud stays the slowed DESK_FLIP;
  `CHANT.THUMP_ID` is still 0.
- gg-ez is played whole (7.2 s) and global.
- a liquidation now waits SCRATCH_LEAD 0.45 s after the record scratch
  before BULLET TIME starts (a beat of freeze). Set 0 to overlap them.

**Fixed while in there:** the GAME place never applied the SOUND EFFECTS
setting (MenuController, which did, is dormant there; nothing else read
ProfileSync's settings). New `client/Audio.client.luau` applies SFX and
MUSIC from ProfileSync in both roles. The MUSIC slider (it existed, wired
to nothing) now drives `SoundService.BS_Music`.

**Background music:** corporate-lofi on the floor (GAME role) at
`MUSIC.FLOOR_VOLUME` 0.25 x the MUSIC slider; woofWoof in the MENU at 0.3.
Ducked to 50% (0.6 s) while any `duck` sound plays (mog, larp, drums,
VERA, chest-thump, lift music). Measured in Studio (MENU role): 0.30 ->
0.15 in 0.5 s while the mog song played, back to 0.30 0.5 s after it.
**Unverified:** the floor track and its settlement fade (SILENT_IN) only
run in the GAME place; Studio boots as MENU.

**Soundboard:** dev panel, NEW tab, first section SOUNDBOARD: STOP THE
SOUNDBOARD + 39 rows (label = name, sub = "<length> s · <where>").
Clicked through the real DevRequest remote: DRUMROLL played, SNEEZE
replaced it, STOP stopped it, nothing left in the place. Studio-only.

**Tests:** new suite `Sounds` (16): 16/16 green (alone, after two test-side fixes: the peel needed a clear patch of floor, the bubble is 0.15 s after `lineAt`), and 16/16 again inside the big run below. With every suite of a
touched file: Sounds, Bodies, Scenes, OfficeComedy, OfficeDrills, Spectacle, StuntsFlex, Stunts, Mechanics, Purchases, PenCoffee, Config, Memes in one Play run: **147 passed, 2 failed, 0 skipped (1629 s)**. The two failures (Memes "the cuffs go on…": the officer never reached; Bodies "the sneeze flips the desk": TRC_Bin moved < 1 stud) both **passed re-run alone (2/2)**: flaky, not the sounds. The Mechanics VERA test was updated: the song slot is now the bank's greeting, on her ball, trimmed.

**Notes / follow-ups**
- server-played global sounds live in `Workspace.BS_BankSounds` (playback
  from the server replicates reliably there); client ones in SoundService.
- SoundBank's history is per Lua context (a require from the MCP is a
  fresh copy); tests and probes read it in the game's own context.
- THE SNAP thunder, PUMP hiss, chant HUM/BELL, BOSS_MUSIC, BGM: still
  silent slots, waiting for audio.


## 2026-10-04 — verified together

Final verifier after P1-P3. Never published.

**Syntax:** all 124 `.luau` files under `src/` OK. **Resync:** `same=124
changed=[]` (P3 had synced last; Rojo on 34890 also pushed the DevPanel edit
below into Edit live, so the second resync was `same=124` too).

**FULL SUITE, Broke Street, Play, 1 player: 211 passed, 0 failed, 0 skipped
(1559.0 s), first run, no re-runs.** The chimp test passed in place (#46).

**The stall on Scenes/"the chimp roams the floor…" (P2's run): not the code.**
Measured, in order:
1. The test alone: passed (42.3 s). The test player stood clear of the chimp's
   path, no slip.
2. The test alone with the player put ON the first peel the chimp dropped
   (6.6 s in): the 20 Hz watch fired, `Bodies:ragdoll` 1.6 s, the player was
   standing again 1.9 s later, the peel was gone; the test still passed
   (42.9 s). The chimp drops 4 peels, so losing one to a slip leaves the
   "≥ 1 peel on the floor" assert true. Nothing in `_watchPeel` / `slipOnPeel`
   / `Bodies:ragdoll` yields (read: the arc loop is 0.55 s, the ragdoll path
   has no waits).
3. The EventDirector bypass is live while tests run (`setBypass` → the
   runner's `isRunning`; read in Main, and EventDirector 5/5 checks it).
   `t.fortuneLand`
   (how the test summons the chimp) goes through `fortune:trigger` and lands.
4. The full suite: passed at the same spot (46th test).
So P2's ~340 s hang was the known Studio stall (2026-10-03 entry below: the
simulation stops for ~5-6 min, a test overruns its timeout by ~340 s). The
runner's 80 s timeout could not fire because the server itself was not
running. Nothing was changed for it; no test was loosened.
- Also seen: Play was stopped once mid-test by something outside this pass
  (the output just ends with "[Save] flushed 1 profile(s) on close", no error;
  nothing in `src/` ends a session in MENU role). Restarted and resumed.

**The peel, walked over for real** (P3 had only placed the player on one):
on the Client, out of the menu (LaunchRun local), `Humanoid:MoveTo` straight
across a peel: the server slipped them (`lastPeelSlip` limp=true, peel gone),
the client saw BSRagdoll ~0.5 s in, slid, and stood up 1.6 s later. The
client was ~3 studs past the peel when the flag arrived (replication lag;
the body is limp from the server's position). Note: a body kept anchored by
the MENU on its own client does not move on the server, so peels cannot be
walked over from the menu.

**Dev panel NEW tab** (`DevPanel.luau`): 52 rows, none blocked. New action
`scene.peel` (SCENES · VISITORS AND DRESSING, "A BANANA PEEL", one peel 4
studs in front of you, stays until the bell). New section SECOND PLAYTEST:
EVENT DIRECTOR (`dir.report`), THE CHIMP, BACK (the clean jacket back),
A BANANA PEEL. Subtitles updated instead of duplicating rows: GRR MONDAYS
("the white-out, the bear, FACEPLATE"), VERA ("her next tip, her sign, her
line in chat"), ASSEMBLE / GROUP PHOTO ("real bodies"). Measured: the peel row
ran ("A banana peel, 4 studs ahead."), the director row ran (day 0, budget
0/2, tier ≤ 1).

**Still unverified:** everything P1-P3 listed as look-only (camera orbits,
the chat bubble, FACEPLATE's look). Nothing failing.

## 2026-10-04 — P3: real bodies in the shots, the chimp's back, VERA's name, banana peels

Never published. Measured in Studio (Broke Street, Play, 1 player).

**ASSEMBLE SHOT + GROUP PHOTO use the real characters** (`Services/Spectacle`).
No clones of players anywhere in the world. `borrow` takes the body out of
its chair (the seat is Disabled so the client cannot re-sit it), anchors the
root where the shot wants it, hides the name; `turnHeld` poses it and records
every joint frame it turns; `giveBack` writes every joint back, restores the
seat, the name display and the anchoring, pivots the body to the exact CFrame
it was taken from, and sits it back in the same chair. The photo's pose (the
worst moment of the day) is now struck by the real body for the count. The
gallery picture is a still `snapshot` of the posed bodies taken at the flash
and built straight into ServerStorage (moved to the STAGE frame the gallery
lens fits) — it is never parented to the world. Leaving/respawning mid-shot
hands back (a respawned body is left alone). Unmovable players (root already
anchored — arrest, jail, lift, stunt — or ragdolled) are LEFT OUT of the shot;
no NPC stand-ins were built for them.
Measured: put back 0.000 studs / 0.00° (standing), 0.000 / 0.001 studs back in
the chair after photo / assemble, joints identical, `copiesOf(player)` = 0
during and after both shots, 4 joint frames turned for the pose.

**The chimp's back** (`SetPieces:_chimpSuit`). A ray grid from behind the
suited chimp showed the jacket back mottled with fur: (1) `CHM_Tufts` — the
back-hair mesh, z 0.40..0.83 behind a jacket that ends at 0.72 — poked through
in brown patches (58 back rays, 24/25 from the sides, 41 from above-behind):
that was the "disease"; (2) the sleeves (arm mesh grown 1.05x about its centre)
pushed each arm's inner face outward, leaving a brown strip of arm between
sleeve and jacket (46 back rays, 62 front). Fix: the tufts are hidden while he
wears the suit, and a second navy sleeve shell (`CHM_SuitSleevesIn`, 0.985 in
X, 1.05 in Y/Z) covers the inner faces. After: 0 fur hits from back, front,
sides and above-behind; the Scenes tie test now asserts it (1235 rays hit him,
0 hit fur).

**VERA's name** (`Services/MechanicsVera`, `client/Mechanics.client`).
She carries a sign on a stick: a navy plate, gold edge, VERA in white, world
SurfaceGuis on both faces (no BillboardGui), stays upright while she hops
(UpVector.Y 1.0000, bottom 0.90 studs over her head); "VERA" 89x48 px of 179x62.
On arrival she says `MECHANICS.VERA.ARRIVE` ("It's me. It's VERA.") in a real
chat bubble (new `vera_say` packet -> `TextChatService:DisplayBubble` on every
client) and plays `MECHANICS.VERA.SONG_ID` from her body if it is set (0 =
nothing). Config: two lines appended (`-- OCT4 P3`).

**Banana peels make you slip** (`SetPieces:_watchPeel` / `slipOnPeel`).
The peels are inert (CanTouch off), so a Heartbeat watch (20 Hz) checks live
peels against standing players' roots (within 1.15 studs flat, feet on the
floor; seated / anchored / limp players are skipped). A slip: `Bodies:ragdoll
(player, 1.6, push = the way they were going)`, feet and lower legs flung
forward-up (feet out), the peel arcs off behind them (rose 3.2 studs) and is
destroyed. Once per peel (`Slipped` attribute). Bodies restores the body.

**Tests** — Spectacle 12/12 (new: real bodies from the chair, back in it, no
copies; assemble/photo now assert the real body, exact hand-back, 0 copies),
Bodies 9/9 (new: banana peel slip, restore exact, once per peel), Mechanics
11/11 (vera ball now checks the sign, both faces, Scale, upright, the arrival
line, the empty song slot), Scenes 20/20 (tie test checks the jacket back).
One fix on the way: the new seated test left the player beside a chair, and the
next (camera, running in circles) test ran into it and sat — the test now moves
the player clear afterwards; the camera test then passed.

**Unverified:** the chat bubble itself (CoreGui, not readable; `DisplayBubble`
was called on the Client datamodel without error, BubbleChat enabled); the
peel test's server `Humanoid:MoveTo` did not move the client's body, so the
test put the player on the peel and the watch fired — a real walk-over relies
on the same position check but was not driven; the look of the camera orbits
around the real bodies (RenderStepped); a song with a real SONG_ID (0 now).
**Blender TODO:** VERA's sign (Parts + SurfaceGui), the chimp's suit (still
cloned, dyed meshes).

## 2026-10-04 — P2: event pacing (the EventDirector)

The owner got three events at once on day 1. Every random scheduler now asks
ONE director, `src/server/Services/EventDirector.luau` (singleton, `.get()`),
before it starts anything. The services keep their own odds, pools and feel;
the director only says yes/no and holds the floor. Config: `Config.EVENT_DIRECTOR`
(appended block). Never published.

**The rules as built**
1. One at a time: a granted event holds the floor for `SECONDS[kind]` (+ its
   telegraph lead; `DEFAULT_SECONDS` 20, cap `MAX_HOLD` 75) or until
   `done(kind)`, then `BREATH` 6 s.
2. `GAP` 25 s between any two starts (`GAP_DAY1` 40 s).
3. Quiet windows: nothing starts in the first 20 s or lands in the last 15 s.
4. Bad moments (blockers wired in Main): margin call / boss fight, liquidation
   beat (Bodies.liquidating + 8 s after any liquidation), arrest
   (ArrestStaging.active / Heat._arresting), a SetPieces scene, the elevator,
   the fire drill, the HR meeting, GRR/mango/reply-all still running, the
   group photo, the assemble shot, the chest-thump chant. A blocker that stays
   on past its maxHold (30-120 s) stops blocking, so a record nobody closed
   cannot silence a run.
5. Ramp: per-day budget rolled at the bell, `BUDGET` {2-3, 3-4, 3-5, 4-5, 4-6,
   5-6, 5-7}; max intensity `MAX_TIER` {1, 2, 2, 3}; indexed by run day,
   shifted after day 1 by `EVENT_RAMP_SHIFT`. Intensity = max(caller tier,
   `EVENT_TIERS` harm, `EVENT_DIRECTOR.WILD` loudness: pool party, chimp band,
   low gravity, casual friday, fire drill are 2 → never on day 1).
6. Pace: the k-th budgeted start waits for 20 + k × (265 s / budget) × 0.6, so
   a small budget spreads over the day.
- Flavours: normal · reserved (GRR MONDAYS reserves its slot when planned,
  skips pace) · free (morning chain: holds the floor, no budget) · ambient
  (VERA tips, phone, expired can: quiet windows + bad moments + not while
  something runs; nothing counted) · force (players caused it: always granted,
  recorded so the next random event spaces after it).
- Bypass: everything is granted while the test runner runs; dev-panel buttons
  and tests call the services' fire functions directly and never reach it.
  An unwired director (Main's block failed) grants everything.
- Dev panel: EVENTS group, "EVENT DIRECTOR" (read-only report). No new tab.

**Every scheduler and its new gate**
| scheduler | where | gate |
|---|---|---|
| Fortune roll (blessings/curses, Poisson 1.2/day) | Fortune:_autoTrigger | tier filter on the pool, then `defer` (refused: the pick waits ≤ 75 s; no new roll while it waits) |
| Fortune colour roll (2.4/day: SetPieces + SetPiecesMemes scenes, Pranks rows, pen/coffee) | Fortune:_autoColour | same |
| Fortune.triggerSide (answered phone pays off) | Fortune | forced note |
| Market Events (planned at the bell) | Events:_directorGate | asked at the telegraph; refused → pushed back 2 s, dropped past the window or after 75 s |
| Shop manipulation items | Events:manipulate | forced note |
| GRR MONDAYS (day 1) | OfficeComedy `_officeSchedule` | reserve + defer |
| ANOTHER MANGO | same | defer; dropped → can roll again another day |
| REPLY ALL | same | defer |
| FIRE DRILL / HR MEETING / ELEVATOR | OfficeDrills `_drillSchedule` | defer (`entry.deferred` / `entry.dropped`) |
| MONEY PILE | Spectacle:_step | request, retry 2 s for ≤ 75 s |
| ASSEMBLE SHOT (all in profit) | Spectacle:_step | request; refused, it keeps waiting |
| THE SNEEZE | Bodies:_scheduleSneeze | defer |
| expired can (THE CRAWL roll) | Bodies:onVend / onEat | ambient at the vend (refused = a normal snack); drinking it = forced note |
| morning CHAIN / BIG HEAD | Pranks:onPhase | defer, free |
| VERA tips | Mechanics:_veraMayTip | ambient (refused: the tip is late) |
| desk phone ring | DeskCalls:tick | ambient, retry in 3 s |
| bought stunts | Stunts:_perform | forced note |

Left alone, on purpose: News feed and Floor Desk bulletins (not events);
the GG SAY IT offer (player-triggered); boss fight, ragdoll / bullet time,
liquidation face (reactions — the first two are blockers); Heat's DANGER arrest
roll (a consequence of Heat ≥ 90, a blocker while it runs); the group photo
(at the bell, outside trading); VERA's greeting line.

**Simulation** (`Dev/EventDirectorSim`, a fresh director on a fake clock with
every scheduler above modelled from Config, a margin call and a liquidation
planted each day; lune, 40 seeds × 7 days, 0 rule breaks per difficulty).
Budgeted starts per day, day 1 → 7:
- Intern  2.52 · 3.30 · 3.33 · 3.67 · 4.15 · 4.15 · 4.62
- Broker  2.52 · 3.35 · 3.88 · 4.20 · 4.45 · 4.80 · 4.80
- Wolf    2.52 · 4.38 · 4.75 · 5.03 · 5.38 · 5.05 · 5.30
(+1 free morning chain from day 2 when somebody won/lost; + bought stunts.)

**Tests**: new suite `EventDirector` (5): the simulation (3 difficulties × 20
seeds), three rule tests (quiet/one-at-a-time/breath/gap; day-1 budget+tier,
pace, reservation; bad moments, liquidation, ambient, force, defer, bypass,
unwired), and the live wiring (wired, ≥ 10 blockers, bypassed during tests,
hooks present).
- Studio (Broke Street, Play, 1 player): **EventDirector 5/5** (simulation
  381 ms). Live, un-bypassed day 1 (dev-tainted): GRR MONDAYS reserved and
  started at 51 s; VERA tips and the phone refused while it ran ("bad moment:
  office comedy" / "busy"); a colour roll (PRANK_LONG_NARROW) waited its turn.
- **FULL suite NOT completed**: started (211 tests), 45/45 passed, then sat on
  Scenes/"the chimp roams the floor..." (a stall or a slow test — not
  diagnosed); stopped when this lane had to hand back. Re-run the full suite.
- Note: the report's refusal count counts every retry of a waiting ask.

## 2026-10-04 — P1: GRR MONDAYS white-out, the FACEPLATE post, the TV card

Owner's second playtest (docs/notes/OCT4_FIXES.md P1, her screenshot 9.png). Never published.

**White-out, not cyan** (`Services/OfficeComedy.luau`). The printer sprays
correction fluid: every body part off-white (246,244,236), SmoothPlastic,
Reflectance 0; Shirt/Pants templates and ShirtGraphic cleared (Clothing.Color3
can only darken, so "white clothes" = the white body showing); accessory
MeshPart / SpecialMesh textures cleared; non-head SurfaceAppearances parked in
`ServerStorage.GRR_WhiteOutParked` (Parent is the saved value) and destroyed if
their body is gone at restore. **The face is left exactly as it was**: a classic
`Head.face` decal is not touched, and a dynamic head's SurfaceAppearance (which
IS the face) stays. Flecks are small falling white particles, the splat comes
off the chest not the face, the glob is a smaller white ball. New: a little
**WHITE-OUT bottle** (`GRR_WhiteOutBottle`, Parts, SurfaceGui label) drops off
them and rolls away (measured 7.15 studs in 1.2 s, 22 rad/s), tracked, gone at
the bell or after `G.BOTTLE_LIFE` (14 s). Restore paths are the same saved-value
loop; `unpark` added after it. Internal ids (`_tonerOn`, `GRR_Dust`, DevPanel
`tonerOff`) unchanged. Config untouched (its CAPTION / toner comments are stale
text only).

**FACEPLATE post** (`UI/Faceplate.luau`). Was: a cyan-washed headshot cropped to
the eyes, four huge cyan blobs overflowing the photo, comments as one RichText
line. Now: a navy card with a square paper-bordered headshot (Fit, untinted),
5 small splats + 6 flecks at the edges, clipped to the print (nearest splat edge
0.38 photo-widths from the centre); byline row (bear, "the bear", "Just now");
"GRR MONDAYS" on its own line; likes/comments drawn by the NEWS feed's own
`Phone:_engagement`; a rule; 3 comments as name (Oswald 15, DIM) + text (16,
white) side by side. Same photo on the compose screen.

**Why "whoisthis" (root cause, measured):** nothing stripped the spaces. The
string reached the label intact (TextBounds "who is this" 69 px vs "whoisthis"
63 px). Theme.FACE.BODY is `Font.fromEnum(Gotham)` = GothamSSm **Regular**, whose
space at 15 px is 3 px against a 4 px "i" advance, narrower than the gaps the
font leaves between its own letters, so the words ran together on screen. The
bold name in the same row has a 4 px space, which is why it read. Fix: the
comment text uses GothamSSm Medium at 16 px (space measured 4 px) and is a plain
label (no RichText). Other BODY 15 px text (phone MESSAGES rows) has the same
narrow space; not changed here.

**TV card** (`UI/Throwback.luau` + the packet). No cyan tint on the headshot,
no cyan layer; the same small white splats at the photo's edges, clipped. The
caption is now "First day. The printer was waiting." and the footer "BY THE
BEAR" (set in OfficeComedy; `G.TV_CAPTION` / `G.BEAR_FOOT` override), because the
TV text is TextScaled: canvas TextBounds now caption 3 lines x 30 px, head 31,
footer 26, @tag 22, so about 20 / 20 / 17 / 14 px on screen from the nearest
desk (28 studs, FOV 55, 841 tall: 0.656 screen px per canvas px). Before:
caption ~22 px lines (14.8 on screen), footer 14 px (9 on screen). No overlaps.

**Measured in the Client datamodel at 1393x841** (phone content 304x484): the
post's labels the bear 17, Just now 14, GRR MONDAYS 22, counts 14, names 15,
comments 16; all TextFits; no overlapping boxes; last comment ends 22 px above
the content's bottom; compose screen the same. Positions/sizes all Scale (the
phone's fixed TextSize, its own UIScale), padding in Scale.

**Tests** (`Dev/Tests/OfficeComedy.luau`): the GRR test now asserts the coat is
white (lum > 0.9, channel spread < 0.06), every part SmoothPlastic and
Reflectance 0, shirt/pants/graphic/mesh textures cleared, no SurfaceAppearance
left except the head's, the face untouched, non-face decals covered, the bottle
labelled WHITE-OUT, unanchored and rolling, gone at the bell, nothing left
parked; the snapshot now also restores Material, Reflectance, templates, decal
Transparency, SpecialMesh TextureId, SurfaceAppearance Parent.
**OfficeComedy 8/8 passed** (67.8 s) twice in Studio (Broke Street, Play, 1 player).
`Faceplate.state` gained `layout`, `photoRect`, `splats`, `photoTint`.

**Unverified:** how it LOOKS (no screenshots: measured only); a character with
layered clothing / PBR SurfaceAppearance clothing (the test avatar has Pants
only); the bottle rolling under a desk on a crowded floor. **Blender TODO:** the
WHITE-OUT bottle (Parts now).

## 2026-10-03 (playtest) — verified together

Final verifier after W1-W5. Never published.

**Syntax:** all 121 `.luau` files under `src/` OK (`tools/syntaxcheck.luau`).
**Resync:** first push `same=121 changed=[]` (W3 had synced last); every later
push listed only the files edited in this pass.

**FULL SUITE, Broke Street, Play, 1 player — 204 tests.**
- Run 1 (the W1-W5 code as handed over): **201 passed, 3 failed** (1798.6 s).
  Fails: the fire-drill carry ("standing on the floor" got 6.31 vs 3.45), the
  lift respawn camera (pitch -0.16 vs -0.35), the Spectacle running-camera test
  (346 s: a Studio stall, below).
- Run 2 (after the fixes below): **196 passed, 8 failed** (3740.2 s). 7 of the 8
  ran 336-360 s each against 25-90 s timeouts: STUDIO STALLS, not the code (see
  below). The 8th was the Spectacle camera test again ("camera not on the
  player", 46.6 studs) — fixed (item 3).
- **Targeted re-run of all 8 + the 3 OfficeDrills camera/carry tests: 10/11**,
  the 11th (GRR MONDAYS) stall-hit again (350 s); then `OfficeComedy` alone:
  **8/8** (GRR MONDAYS 27.4 s). So every one of the 204 has passed on the
  final code; no failure is left that is not a stall.
- Fire-drill carry since the fix: passed 4 runs out of 4 (two targeted, run 2,
  the re-run). Camera tests (lift running, lift respawn, photo + assemble
  running): passed in every non-stalled run since the fixes.

**The Studio stalls (environment, documented, not fixed).** Several times an
hour this Studio stopped simulating for ~5-6 min: MCP calls to the Server
datamodel timed out, Studio's CPU dropped to ~0.3 s per 10 s (logged every
10 s), `DistributedGameTime` fell minutes behind wall time, and whichever test
was running blew its wall-clock timeout (every such fail has a duration of
336-369 s). It happened with no MCP call in flight, so it is not the polling.
Other Studio windows (Animal Boxing, Survive Disasters for Eggs, two unnamed)
and a Roblox Player were open and in the foreground the whole time. A test
that fails in ~340 s in a future run is this, not a regression: re-run it.

What was fixed:
1. **The fire-drill flake (a real bug, now deterministic).** The firefighter
   walks onto the drop spot and the carried player was then stood on that SAME
   spot — inside him. Two symptoms, both seen: the test's floor ray landed on
   his hanging hands (-1.64), or Bodies' unragdoll "floor below" did and stood
   the player up on him (+2.86). `OfficeDrills._carryOut` now sets them down
   1.8 studs in front of him on the room side (a ray checks the spot is clear;
   the old drop spot otherwise). The test now also asserts "not put down
   inside the firefighter" (> 1.2 studs; measured 1.81) and skips the
   firefighter rig in its floor ray. No tolerance loosened.
2. **The camera probe could not tell the menu from a launched client.**
   `Probe.ready` trusted "Custom and unanchored"; a late LOBBY menu return then
   came back on the respawn and the relaunch reset the pitch. MenuController
   now sets a LOCAL player attribute `BS_InMenu` (does not replicate), the
   probe reports it, and `ready` always launches past the menu and needs the
   launched state to hold for 1 s.
3. **CameraBeat follows the body for 1.2 s after giving the camera back.** The
   server puts the body back off the photo spot a moment after the client let
   go; with Studio not rendering, the default camera never caught up and was
   left 46 studs away. After a restore, if the subject jumps > 2 studs, the
   restored angle and zoom are carried with it (stops when anything takes the
   camera, a new restore happens, or after 1.2 s). Harmless when rendering:
   the default camera does the same thing.
4. **Dev panel NEW tab:** `_list` gives 49 NEW rows, none blocked. New section
   THE PLAYTEST FIXES: AIR A FLOOR DESK BULLETIN (W5), THE CHIMP (W4 suit and
   tie), GERALD THE GOLDFISH (W4, no label). Subtitles updated where W1/W2
   changed what a row shows: THE SNEEZE ("it flips"), VERA ("the ball on your
   desk"), GRR MONDAYS ("the ink, the bear, FACEPLATE"), REPLY ALL ("a toast if
   no terminal"), TEXT FROM A ("as a text on your phone"). VERA's ball has no
   action of its own (it comes with her tip); the desk flip is part of SNEEZE.

Files: `Services/OfficeDrills.luau`, `Dev/Tests/OfficeDrills.luau`,
`Dev/Tests/_CameraProbe.luau`, `shared/CameraBeat.luau`,
`client/MenuController.client.luau`, `Services/DevPanel.luau`.

## 2026-10-03 (playtest) — W3: stuck camera, crowd framing, ANOTHER MANGO staging, THINGS TO SAY mentor

**The stuck camera (images 2, 3) — root cause, measured.** In Studio (Client
datamodel; RenderStepped does fire there) with the character running in
circles via `Humanoid:Move`: CameraType, CameraSubject, FieldOfView,
WalkSpeed and AutoRotate all came back correctly after THE ELEVATOR and
THE GROUP PHOTO. The ANGLE did not. Every beat handed back
`CameraType = Custom` and left `Camera.CFrame` where its shot ended, and
Roblox's Classic camera resumes from the camera's current look vector. So
the player inherited the shot's angle — look.Y **-0.68** after the lift (its
steep look down; Popper then pulls in under the ceiling / against the boss
= image 2), look.Y **-0.05** after the photo (the photographer's eye-level
lens, flat behind her at head height = image 3) — and the Classic camera
never re-aims itself, so it stayed until she right-dragged. Running mattered
only because it moved the body away from where the shot was framed.
- New `Shared/CameraBeat.luau`: the one take/release for every camera beat.
  The first taker snapshots type, subject, FOV and the player's OWN angle and
  zoom; the last release gives back a non-Scriptable type, the CURRENT
  Humanoid as subject (respawn-proof), the FOV, and re-aims the player's own
  angle at where the body is now (pitch clamped -0.62..0.15). `behind=true`
  (the lift: the body comes out somewhere new) sits behind them the way they
  face. Watchdog per take; a respawn releases everything; nested beats share
  one snapshot; a camera something else made Scriptable (menu, tutorial film,
  dev preview) is never taken.
- Routed through it: THE ELEVATOR (OfficeDrills.client), THE GROUP PHOTO and
  THE ASSEMBLE SHOT (Spectacle.client), BULLET TIME (Bodies.client). The lift
  and bullet-time render steps moved from Camera+1 to Camera+5 and set
  `Focus`, so CameraBounds (Camera+1, reads Focus) cannot yank them.
  TutorialFilm already restores its CFrame; left alone.
- Studio-only probe: when a suite makes `ReplicatedStorage.BS_CameraProbe`,
  CameraBeat answers with the camera state and can drive the character
  (run in circles, seats disabled) — so the suites measure the CLIENT camera
  after a beat started while running. Helper: `Dev/Tests/_CameraProbe.luau`.

**Framing grows with the crowd.** New `Shared/ShotFraming.luau` (pure): each
person is a 2.4 x 6 x 1.4 box on their feet; a shot fits when every corner
projects inside the frustum with an 8% margin. GROUP PHOTO: the lens (and
tripod + photographer) is backed off along the group's facing until everyone
fits at 4:3 / FOV 48 (never under 6 studs); the client then widens FOV for
its own aspect at the end of its push. The gallery frame's ViewportFrame
camera uses the same fit. ASSEMBLE: the server sends everyone's feet; the
client's orbit radius is the smallest from which all fit at every angle at
both ends of the rise (was ring + 7.5).

**ANOTHER MANGO staging.** It now happens at a small table (MNG_Table, Parts —
Blender TODO) put out in the middle of the open floor: the clearest 9 x 9
spot nearest the floor centre that the lift can route to. The table is
parented outside the stage folder and queryable, so the planner routes round
it. Every walk-in is planned BEFORE anybody spawns; a crowd spot with no
route is dropped (no straight-line fallback through walls); the waiter does
not walk if he has no route. The table goes at the bell with the mango.

**THINGS TO SAY.** The easel was CanQuery-off in the stage folder: the
planner could not see it, the mentor's spot (1.9, 1.9) put him inside the
pad. Now: easel queryable and out of the stage folder (routes go round it),
patch 8.6 wide, the mentor at (2.9, 2.2) beside it facing his interns, and
no straight-line fallback route (he is placed at his spot instead).

**Tests (Studio, Play, this session).**
- OfficeDrills (10) + Spectacle (11), last full run together: 18/21. The 3
  failures were exactly the 3 new client-camera tests, from the harness: the
  runner's LOBBY drop between tests brings the client's menu back, and the
  Studio window had stopped rendering (no RenderStepped, so the probe's
  Humanoid:Move did nothing). The probe now drives on Heartbeat too and
  launches past the menu; targeted rerun 3/3. Earlier full runs: Spectacle
  10/11 (the camera test hit a require-path bug, fixed), OfficeDrills 8/10.
  New in Spectacle: the framing maths for 1/4/8 (photo lens 8.25 / 10.00 /
  10.75 studs, orbit radius 11.40 / 11.65 / 15.35 for rings 4.40 / 4.40 /
  7.60; every corner in frame at 4:3, 1393x841 and 16:9), the live packets
  carry everyone's feet. The fire-drill carry test failed once ("standing on
  the floor" -1.64) and passed in the two runs after: flaky, not W3's code.
- OfficeComedy + Memes full: 22/22 (the mango staging test: table at
  (5, 0, 0), 2 studs from the floor centre, 9 routes, none through a wall,
  desk or the table; the mentor: no part inside the easel, facing his
  interns dot 0.76).
- Camera STATE measured on the client while running (rendering window):
  after THE ELEVATOR look.Y -0.30 (was -0.68 before the fix), after THE GROUP
  PHOTO -0.28 (was -0.05), after BULLET TIME -0.30; Custom, Humanoid subject,
  FOV 55, WalkSpeed 16, AutoRotate on, unanchored, nothing holding it; a
  respawn mid-ride hands the new body a normal camera.

**Not verified.** The shots' framing on screen (render-step CFrames) — the
maths is tested, the picture is not. Whether the restored angle FEELS right
after the lift (it now sits behind her at her own pitch). The orbit can now
reach ~15 studs from the bull with 8 people: it may pass through desks or
the CameraBounds shell (CameraBounds runs before the shot and does not pull
a Scriptable shot in). Blender TODO: MNG_Table (Parts table).

## 2026-10-03 (playtest) — W1: THE SNEEZE flips the desk, VERA comes in

**THE SNEEZE flips the desk** (`Services/Bodies.luau`, `Bodies:_flipDesk`).
The blown props and papers are unchanged; now the nearest trader station's
desk also does a table flip: up, over its long axis (top going away from the
sneezer) and down UPSIDE DOWN on its own footprint, a few degrees skewed.
Not over the edge: the stations are back to back with 1.7 studs between them
and the chair is in front, so a desk on its side would land on a neighbour or
a person. What did not blow (monitor, keyboard, phone, the bin under the
desk) tumbles off the nearer end of the desk onto the floor, on its side.
All of it is ANCHORED and tweened on the server (BulkMoveTo per Heartbeat,
~1.2 s), never physics, and in BS_Actors while flipped, so it can neither
trap nor fling a player. The chair is never touched (ChairService's). The
station carries `BS_SneezeFlipped` until the bell; Interactables' player
desk flip now refuses such a station (one guarded line in `_flipDesk`), and
the sneeze skips a station the player flip has loose. Restored exactly at the
bell (CFrame, group, CanCollide, Anchored) with the props.
Measured (Bodies suite, new test): TraderStation_2 flipped, desk top UpVector.Y
< -0.95, desk 0.00..3.28 on a 0.00 floor, 4 units off it (phone, monitor, bin,
keyboard) each with its lowest point on the floor and >1 stud from home; the
sneezer moved < 3 studs; BS_Actors x BS_Players not collidable; the player flip
refused; every part back exactly after the bell.

**VERA actually comes in** (new `Services/MechanicsVera.luau`, installed in
`Mechanics:start()` behind a guarded pcall, removed from `_clearAll`). While
anybody's VERA is live today (greeted, or a tip up) a little smiley yellow
sphere (2 studs, the terminal face's eyes and ring smile on a SurfaceGui, all
Scale) comes out of the lift and hop-bounces round the floor: a wall (still
blocked 5 studs up) bounces her back like a ball, low things she hops over,
now and then she hops up onto a desk and sits. When a player gets a tip she
hops to THAT player's desk (nearest DSK_Top to them, a clear patch of it
nearest them), sits facing them and bobs until the tip is followed, ignored
or runs out, then hops down. When anybody's VERA goes wrong today her sphere
goes wrong the same way (sour yellow, long eyes, wide grin, tilt, a shudder on
landing; attribute `Wrong`). Gone at the bell. Anchored, CanCollide/CanQuery/
CanTouch off, BS_Actors: she never touches a player. No banner. She reads
Mechanics' own state (`trading`, `vera[name]`), no other wiring.
Measured (Mechanics suite, new test): came out within 4 studs of the lift
door, hopping; put 3 studs off Wall_E_Low heading in, she bounced (heading
-1.00, x 42.9 vs the wall at 55.0); sat on the tipped player's desk, bottom on
the top within 0.12, over the top at (4.10, -1.06), facing them; left after the
ignore; went wrong on the stage-3 tip; removed at the bell and stayed gone.
Client datamodel: the ball and its face replicate (Root 128x128 px at 64 px/stud,
eyes 9x38 px when wrong).

Tests: **Bodies 8/8, Mechanics 11/11** green in Studio (2026-10-03, ~18:55).
Unverified: how the SurfaceGui face reads on a Ball part (a flat plane at the
sphere's front: screen_capture does not work, so not looked at); she can land
on a monitor top or pass through a desk mid-hop (no pathing, by design: she
hops over things); the flip animation's smoothness (server CFrame replication).
Blender TODO: a VERA mesh (a sphere with a modelled face) to replace Part +
SurfaceGui.

## 2026-10-03 (playtest) — W4: looks (chimp, money belt, sweatband, shades, Gerald, phone badge)

Her screenshots 1, 5, 6, 7, 8. Everything worn on a head is now FITTED to the
head that is there: new `Shared/HeadFit.luau` measures the face line
(FaceFrontAttachment), the top of the head (ray down) and the outline at any
height (rays inward from all round, against the head plus its Hair / Face
accessories — not hats, so a cat's ears never stretch a band). A head whose
collision is a box (Box-fidelity MeshPart, or a Part with a SpecialMesh)
is measured as the ellipse inside its box. Parts are welded with Weld + C0.
Since `screen_capture` does not work, a small ray-cast renderer (scratchpad
only, not in the repo) was used to LOOK at the results as PNGs.

1. **The chimp** (image 1) — the red stripe was the callback's TIE: `TIE_OFFSET`
   put the tie's BOTTOM 2.55 up, so it ran 2.55..4.22 — over the face and head.
   Now `SetPieces:_chimpSuit`: every visit a little navy suit (the chimp's own
   CHM_Torso / CHM_Arms meshes cloned 1.05x and dyed navy, so hands and face
   stay fur) plus a white shirt V under the chin; the callback adds the tie laid
   on the measured chest (rays onto the jacket; knot under the chin, blade down
   the chest's slope, pushed out by the measured bulge). Measured: tie 2.10..3.09,
   chin 3.11, torso 1.38..3.02; zero drift over 1461 samples / 257 studs.
2. **THE MONEY BELT** (image 5) — the full-body bill shells are gone. Stacks are
   sized off his chest (bill proportions, 0.29 x 0.06 x 0.12 on the 0.81-wide
   intern; were 0.8 x 0.34 x 0.44), three rows of two on chest and back, hips,
   thighs, upper arms, a shingled second layer, grey tape straps between the
   rows; note face (inked border, portrait ovals) under an ivory PROP strap.
   Config W4 block: STACKS 24, PEEL_EVERY 0.4. Test: every stack within 0.02 of
   its part's surface (or the stack under it), no wrap taller than 0.15.
3. **The gym bro's band** (image 6) — was a box 1.06 x head Size at +0.18, across
   his eyes. Now a 16-segment ring on the forehead (half way from eye line to the
   top of the head), each segment on the measured outline: band 0.26..0.41 on a
   head with eyes at 0.09, top 0.59; every segment within 0.05 of the head.
   Also checked the rest of this week's worn Parts: the **EZ crown** was 1.83
   across on her cat (Size-wide ring on the box top) — now sinks onto the
   measured crown of the head, 1.30 across, worst segment gap 0.005; the **HR
   sticker** floated 0.15 off her chest (Size box) — now on the ray-measured
   chest, back face -0.766 vs chest -0.761. Cuffs are four sizes too big on
   purpose; not changed.
4. **THE GLOW UP's shades** (image 7) — were reflectance-0.35 slabs (read grey)
   under a gold bar. Now round dark lenses (reflectance 0.12) in thin gold rims,
   a bridge, and arms that follow the side of the head back past the ear, sized
   from the measured eye-level width and placed in front of the most forward
   face point behind each lens. On her cat avatar in Studio (head 1.52 x 1.75 x
   1.67, Furry Cape): lenses 0.50 across, 1.10 span on a 1.48 head, 0.08 in front
   of the face. New test fits stand-in heads: plain, big (2.6), furry (Hair ruff
   + Face snout + a Hat that must be ignored).
5. **Gerald's label** (image 8) — the offset-sized BillboardGui (250 x 60 px at
   any distance) is removed. The desk nameplate stays: world-scaled SurfaceGui,
   2.2 studs at most. Test now asserts no BillboardGui on the bowl.
6. **Phone badge** — measured in the Client at 1393x841: "99" at 14 px RobotoMono
   bold is 14 x 14 px; tile badges are 28 x 24, the peek badge 32 x 24. Fits.

Tests (Studio, Play, all green): StuntsFlex 5/5; Memes glow-up 2/2 (one new);
Scenes chimp roam, chimp tie, Gerald 3/3; Mechanics crown 1/1; OfficeDrills
HR 1/1.

- 🟡 Shades on an avatar with a long snout sit in front of the snout (stand-in:
  0.6 in front of the eyes). Right for a muzzle, but they float on a nose-less
  face if a Face accessory sticks out. Not seen on her avatar.
- 🟡 Firefighter helmets (OfficeDrills FIR_Helmet, StuntsSpectacle FF_Helmet) are
  still sized off head.Size; they go on NPC rigs only. Not re-measured.
- ⚪ Blender TODO: sunglasses mesh (round, gold wire frame) to replace the Parts
  in HeadFit.shades; a suited-chimp mesh (jacket, shirt, tie) instead of the
  cloned-and-dyed CHM meshes; a banknote-stack mesh with a paper band, and a
  tape-wrap mesh for the money belt; a terry sweatband; the EZ crown (already
  listed by lane B).

## 2026-10-03 (playtest) — W5: the news / TV (more often, funnier, on every surface)

Her notes: the TV / LIVE announcements should pop up a lot more (every
~20-35 s of trading, never two on top of each other), and be funnier.

What was actually wrong: the feed already posted every 9-20 s, but the LIVE
moment — the TV cutting to the podium — only happened for the biggest Tramp
signals behind a 45 s cooldown (a few times a day), and the wall TV's studio
card was still a five-line PLACEHOLDER that never showed the real wire.

1. **THE FLOOR DESK** (`News.luau`, a second clock). Every
   `Config.NEWS_BULLETIN` MIN-MAX (20-35) s of trading it airs one deadpan
   bulletin about the firm on every surface at once: the TV cuts to the
   podium (`SetPieces:onNewsPost`, `bulletin = true`, hold 8 s), the
   bottom-left LIVE card and the phone's NEWS app (same `NewsPost` remote,
   same `clientView`). Source `DESK` / "Floor Desk" / @FloorDeskLive, appended
   to `Config.NEWS_SOURCES` with weight 0 and no feed pool, so the feed's draw
   can never pick it. Bulletins never move a price, carry no signal, never
   touch the signal/noise bag or the Insider Tip.
   **Spacing:** a bulletin is never deferred; the FEED yields — no feed post
   within 5 s either side of a bulletin (10 s for a Tramp post, which can take
   the podium itself), so two LIVE cards never land together and the TV never
   cuts over itself. Resolved when a slot is set, so an Insider Tip countdown
   never moves. Tramp's podium also refuses to cut while a bulletin is up.
   **Cost, stated plainly:** the feed now posts about 75% as often (1 per
   19.4 s vs 1 per 14.5 s in the simulation); the signal ratio is unchanged.
   Total LIVE cards per minute go up (~3.1 + ~2.2 bulletins). If the feed
   feels thin, lower `NEWS_BULLETIN.GAP`.
2. **65 bulletins** (`Headlines.BULLETIN`), ALL CAPS, the fortune-banner
   voice read by a newsreader: the interns, Gerald, the chimp, the bull, the
   SEC, the vending machine, the printer, Vera, A, the raccoon, the LARP
   crowd, gurus, bad traders. No "!", no banned words, no real people or
   brands ("roller skates", not the trademark), PG-13. Hard rule kept: nothing
   sexual and nothing involving minors in any form — the owner asked for that
   and it was declined; it would get the experience removed.
3. **The wall TV reads the real wire** (`WallDisplays`): newest post on the
   studio card, the two before it in the crawl (placeholder only until the
   first post). The crawl's width now follows its copy, so a long line keeps
   its letter height instead of being TextScaled tiny.
4. **Phone home "LATEST ON THE WIRE" card** 104 -> 120 px, text box 38 -> 54
   (three lines at 15 px); it was cutting long headlines (TextFits false).
5. Dev panel: EVENTS / THE FLOOR -> AIR A FLOOR DESK BULLETIN.

Measured (Broke Street, Play, 1393x841, UIScale 0.934):
- ✅ `News` suite **3/3** (34.7 s). Cadence: 20 simulated 300 s days at
  30 Hz — 204 bulletins, gaps **20.07-34.87 s**, closest two posts **5.00 s**,
  Tramp post to bulletin **10.00 s**, 304 feed countdowns kept (worst drift
  0.033 s = one tick). Live: first bulletin at 34.6 s of real trading, the TV
  cut logged; the client view carries no signal/bulletin flag.
- ✅ LIVE card: all 65 bulletins fit the real headline label on one line
  (tallest 15 of 39 px box), headline 15.9 px, source 14.9 px.
- ✅ Phone NEWS feed: bulletins wrap and fit (16 px). Home LATEST card:
  65/65 fit after the resize (tallest 45 of 54 px), 16 px clear of the screen
  bottom. Measured by applying the same sizes to the live instance; the code
  change was resynced after, not re-played.
- ✅ TV: podium on air for the bulletin; studio card shows the live bulletin,
  crawl text 26 px of a 232 px TV.
- ⚪ The LIVE card (Alerts) is offset-on-a-UIScale-canvas, as all of Alerts
  is; not rewritten to Scale here. TV podium figure for a desk bulletin is the
  same suited figure as Tramp's — reads as an anchor; fine for now.

---

## 2026-10-03 (playtest) — W2: GRR MONDAYS teddy bear + FACEPLATE, REPLY ALL visible, TEXT FROM A on the phone

**GRR MONDAYS.** The photographer is now a teddy bear (`GRR_Bear`, Parts,
anchored, glided like the raccoon; no Humanoid), out of the lift, up to the
inked player, right arm up with a phone in the paw, two flashes. Then every
player's phone (the real handset, UI/Phone) slides up into **FACEPLATE**, a new
module `client/UI/Faceplate.luau`: an original, unbranded feed (blue-ish header,
no logo) drawn into the phone with its own `_appFrame`. The bear types
GRR MONDAYS letter by letter, the photo is the player's headshot under the TV
card's cyan ink, WITH <name>, SEND → SENT, the post goes up, likes count up,
three comments arrive. Then the phone goes back to what it was doing and the
TV card cuts in as before (`foot` now PHOTOGRAPHED BY THE BEAR). FACEPLATE has
no home tile. The phone's ScreenGui (8) sits under the terminal (20), so while
the post (or A's buzz) is up it is lifted to 24 and put back after.
Measured in the Client: compose → sent → post, typed/with/likes all TextFits,
22 px typed text, header 46,88,168, phone fully on screen at 1393x841,
DisplayOrder 24 during, 8 and phone closed on HOME after. Bear 1.9 x 2.9 x 1.2,
18 parts; photographed from 3.5 studs; gone at the bell.

**REPLY ALL root cause.** The email was only ever drawn INSIDE the trading
terminal's shell, and only shown while `Terminal:isVisible()`. Fired from the
dev button (or any time she was not sitting at a desk) the card was built with
`Visible=false`, waited 60 s for the terminal to open, then timed out unseen —
measured: `built=true, visible=false, terminalOpen=false`. Fix: the same card
builder now also drops the email in as a top-right toast (own ScreenGui
`BS_ReplyAllToast`, order 23, Scale-sized 0.27 x 0.26) with a ping when the
terminal is shut, for `hold` seconds; opening the terminal moves it onto the
terminal. Measured: toast visible at the top right, every label fits (values
19 px, body 2 lines); open → card on, toast off; close after reading → both
off. Also fixed the reply's subject reading "RE: RE: …".

**TEXT FROM A.** Fortune's tip packets now carry `tip = {asset, up}` on land
and `{asset, up, right, dir, pct}` on end (land never says whether A is
right). `OfficeComedy.client` turns them into real texts from "A" in the
phone's MESSAGES with a buzz (the handset shakes, lifts 26 px, pings, sits over
the terminal for 6 s): "BNN is going UP. -A", then "A WAS RIGHT. BNN UP 6.0%.
A has not been in touch since." / "A WAS WRONG. … A has changed their number."
Measured in the Client: both texts in MESSAGES (15 px, fit), peek strip shows
A's line, unread 2, order 24 → 8 after. **Why she could not tell:** the move
was MOVE × newsSensitivity, so a calm ticker moved 1.5% (NRML measured). A's
move is now a flat MOVE (6%) on whichever ticker A names (sensitivity divided
out in Fortune). New Memes test measures the named asset's queued news ramp in
the real market model (rate × 14 s = ±0.06, no other asset ramps).

Tests: OfficeComedy 7/7 (grr test extended: bear, phone in paw, FACEPLATE
packet before the TV, bear gone at the bell). Memes 14/14 (new A test; the old
A test updated for the flat move; the other 12 ran green on the same code).

- 🟡 **Blender TODO:** the teddy bear (`GRR_Bear`, 18 sphere Parts) and its phone.
- 🟡 The Alerts "end" toast for A is still DIM grey for 2 s (Alerts is shared;
  not touched). The phone text is the legible follow-up now.
- ⚪ Unverified: how the toast sits with the dev panel open (the panel is a
  centred modal at order 200 and will cover it until closed); the buzz shake
  is a Rotation wiggle, not a sound of its own (it uses the NEWS ping).

## 2026-10-03 (late) — the NEW tab in the dev panel

Her ask: one place to check only what the October 2 and 3 builds added.
`DevPanel.luau` NEW_LIST: a NEW tab (first on the rail, the panel opens on
it) with 46 rows in 8 sections — BODIES, MECHANICS, THE OFFICE, SPECTACLE,
FLEX STUNTS, OCTOBER 2, THE CHANT EMOTES, THE ROBUX SHOP. Every row is an
ALIAS of the action in its home tab (`new.<n>` → the first registered target),
carrying its gates, so there is no second copy of any logic. Resolved at list
time because Mechanics registers late. The rail now scrolls (16 tabs; bar 4 px,
buttons inset).
- ✅ Measured in Play: 46 / 46 rows resolve, none blocked; ROBUX STATUS run
  through its alias returns the real status; an unknown `new.999` is refused.
- ✅ Client at 1393x841: panel opens on NEW, labels 14–15 px, nothing
  overflows; rail canvas 564 px in a 529 px rail, scrolls.

---

## 2026-10-03 — integration: the October build, together

The seven lanes (V, A, B, C1, C2, D1, D2) were finished separately; this pass
put them together, fixed what fell between them, and ran everything once.
Never published (publish hold).

**FULL SUITE, Broke Street, Play, 1 player: 191 passed, 0 failed, 0 skipped
(1322.9 s).** First full run; no re-runs needed, no warnings from any lane
module in the output. Before it, targeted runs: `OfficeComedy` 7/7,
`OfficeDrills | Memes | Spectacle` 28/28 (one real failure on the way,
fixed — item 2).

What changed:
1. **GRR MONDAYS is printer CYAN, not black** (the lead's call, owner away): a
   body tinted near-black head to toe can read as blackface, a content /
   moderation risk we will not ship. CMYK cyan (0, 174, 239) on every part,
   accessory, clothing layer, face and mesh tint; the ink cloud, the arcing
   blob and the dust are cyan; the TV card's overlay is a cyan layer over a
   cyan-washed headshot. Copy unchanged ("The printer had been waiting.").
   The test asserts every part within 0.06 a channel of the cyan (measured
   16/16, 0.000). **C1's costume conflict, fixed:** OfficeComedy wraps
   `NpcFactory.applyCostume` so the ink is always the OUTERMOST layer —
   lifted (every saved value back) before a costume goes on or comes off,
   re-applied straight after. Measured: a raw `ApplyDescription` over the ink
   leaves 1/16 parts cyan; through the wrap, 17/17 with the costume on, 16/16
   after it comes off, and every value back exactly when the ink goes. New
   test for it.
2. **FIRE DRILL carry is limp.** `Bodies:ragdoll` + `ragdollHold`, started
   BEFORE the drill's hold and undone AFTER it lets go. (The first try did it
   the other way round: the ragdoll saved the hold's anchored root, and the
   test caught the player 1.78 under the floor line just after the drop.)
   Bodies keeps the root joint, so root + lower torso stay one piece the hold
   places every Heartbeat; waist, hips, shoulders and neck hang. Measured:
   hand 2.72 below the root while carried, still 1.90 above him, across,
   face down; put down standing, not ragdolled, root unanchored and owned by
   the player again.
3. **THE BURN uses C2's FIR_Firefighter** (cloned from ServerStorage.SetPieces
   and dressed with C2's own `_dressFirefighter` kit, so both fire
   departments match); falls back to NPC_Firefighter / the dressed
   NPC_Plumber. The test asserts NpcRole FIR_Firefighter + FIR_Helmet.
4. **Invisible server poses, fixed at every site.** Measured in the CLIENT
   datamodel: a turned `Attachment0` on a catalog rig is undone wherever an
   animation plays on that joint (the server's own read is undone too).
   Broken before the fix: GLOW UP's fan intern (shoulders 69-97° off the
   pose), MONEY BELT's intern (29-30°), the pen pitchman's arm (54°); by the
   same mechanism every Stunts `poseArms` on an idling or walking rig
   (followers, party girls, snap interns, gym bro), C2's firefighter carry
   arms and HR's gestures. Already visible: rigs stilled first (C1's
   photographer and laughers, the bull sitter), the crawl's root pitch on the
   player (lying, up.Y 0.03 on the client), the player's own snap arm (hand
   2.44 above the torso centre). SetPieces `armsUp` (the bowl intern) was
   Motor6D-only and did nothing on a catalog body; it now does both.
   The fix reuses lane B's finding: new `shared/PoseTag` — server code calls
   `PoseTag.mark(attachment0, rest)` before turning it; a driver on the server
   and on every client (`client/PoseHold.client`) holds that joint's
   `Transform` at identity on PreSimulation while the attachment is turned
   away from its rest, and lets go by itself once any restore writes the rest
   back (no restore path had to change). Marked in Interactables, Stunts
   (poseArms, foldHips — StuntsFlex/StuntsMemes use these), SetPieces,
   Spectacle, OfficeDrills, OfficeComedy, Bodies (crawl, sneeze). After: fan
   intern, belt intern, pitchman, HR and the player's own pump arms all
   **0.0° off the pose** on the client (and on the server).
5. **THE RACCOON never sits through a monitor.** Lane V's pumpkin rule: the
   victim's desk at 1, 0.8, 0.65 size; then the nearest other desk with room,
   facing the victim; nowhere clear = no raccoon. The test asserts
   `seatClear` and that no visible map part pokes into his bounding box
   (measured: scale 0.80, 0 parts inside him; pace 5.91 / 5.92 at 6).
6. **Boss bar under the toast strip.** `UI/BossBar` top 0.128 -> 0.252. At
   1393x841: the toast is 168..208 px (Alerts canvas 0.934, y 180..222), the
   bar now 212..321 px. NOT live-measured: the Studio viewport reported 1x1
   all session (layouts were stale), so this is the layout arithmetic, not a
   read of AbsolutePosition. 🟡 There is no free band at the top: HUD bar
   ~67..157, toast 168..208, event banner 219..~331. The bar (DisplayOrder
   21) now covers the lower part of an event banner when both are up;
   before, it covered the toast and the HUD bar. Wants her eyes.
7. **Dev panel** (Client, logical px; the panel is 980 x 640 at 1393x841):
   15 tabs need 566 of the rail's 566 (full: no 16th tab without a
   scrollbar); every group's actions fit or scroll (EVENTS 61 rows, SCENES
   33, STUNTS 23, PRANKS 21 scroll in an AutomaticCanvasSize list; the other
   ten fit); 0 labels or subs truncated (TextService widths against each
   row's button width after its pickers). Nothing changed.

Files: `shared/PoseTag.luau` (new), `client/PoseHold.client.luau` (new);
edits in OfficeComedy, OfficeDrills, StuntsSpectacle, SetPiecesMemes,
Interactables, Stunts, SetPieces, Spectacle, Bodies, UI/Throwback,
UI/BossBar; tests OfficeComedy, OfficeDrills, Spectacle, Memes.

**Sound ids the owner must supply** (0 = silent or a fallback; verify each
with `ContentProvider:PreloadAsync` + `TimeLength > 0`):
- `Config.SOUNDS.SNEEZE_ID` — THE SNEEZE
- `Config.STUNTS.FLEX.SNAP.THUNDER_ID` — THE SNAP's storm
- `Config.STUNTS.FLEX.THE_PUMP.HISS_ID` — the arms deflating
- `Config.MECHANICS.CHANT.HUM_ID` — THE HUM (plays nothing until set)
- `Config.MECHANICS.CHANT.BELL_ID` — THE BELL emote (never the lift DING)
- `Config.MECHANICS.CHANT.THUMP_ID`, `DRUM_ID` — optional; they fall back to
  a slowed / quieter DESK_FLIP
- and the PASS_CHANT game-pass id in `Config.ROBUX`: the pass now delivers
  (`DELIVERS.PASS_CHANT = true`); it only needs a real id to go on sale.

**Blender TODOs, every lane** (Parts now):
- C1: MNG_Mango, MNG_Knife, GRR_Phone, GRR_Toner (the cyan ink ball).
- C2: the FIR_Firefighter outfit (turnout coat and helmet; THE BURN's too
  now), HR_GlassRoom, ELV_Car, HR_Sticker (⚪).
- A: SNK_EnergyDrink, SNZ_Paper (⚪).
- B: the EZ crown.
- D1: the storm cloud, the snap platform, the rented-storm sign, the interns'
  phones, the cash stacks + mummy wrap (a money-belt mesh), the gold lapels,
  the ticker board, the gym bro's sweatband.
- D2: PIL_Forklift, BRN_Ladder (bucket, rungs), BRN_Deck, PHO_Tripod, the
  gallery's gold frame (⚪).
- V (the 2026-10-02 batch): RCN_Raccoon, SPK_Pumpkin, TTS_Flipchart,
  CUF_Cuffs, the ghost's sheet and THE EDIT's screen wall (⚪).

**Wants her eyes** (screen_capture does not work; measured, never seen):
- GRR MONDAYS in cyan: how the ink reads on a body and on the TV card.
- The limp fire-drill carry; C2's elevator camera hold and the strobes.
- A: BULLET TIME's framing (render-step camera), how funny the drag looks,
  whether the crawl reads as a crawl, the sneeze wind-up.
- B: all of it — VERA's smile and wrong face, the GG card on the chart, the
  boss bar's new place against an event banner.
- C1: the laugh poses.
- D1: the suits on other avatars, the storm cloud, the plank, the mummy, the
  lightning flicker; R6 bodies; two stunts at once.
- D2: the assemble orbit and the photo's lens cut / flash / ties
  (RenderStepped), the "hands on head" stand-in poses, clothing and lighting
  in the photo frame, the fire through the glass, a 2+ player photo.
- Integration: the poses this pass made visible for the first time — the
  followers, party girls, snap interns, fan intern, mummy intern, gym bro,
  the firefighter's hands, HR's arms, the pen arm, the bowl intern's arms
  up. They were tuned while they never showed; some angles may want a nudge.

---

## 2026-10-03 — lane C1: GRR MONDAYS, ANOTHER MANGO, REPLY ALL

All three are banner-free (the plan asks for half). They live in
`Services/OfficeComedy.luau`, an extension of SetPieces installed by a
guarded block at the end of `SetPieces.luau` (same pattern as
SetPiecesMemes), plus `client/OfficeComedy.client.luau` and the new suite
`Dev/Tests/OfficeComedy.luau`. Config: one block, `-- OCT3 LANE C1`.

| event | when | what happens |
|---|---|---|
| GRR MONDAYS | DAY 1 of a run only, 25-55 s into trading | PRN_Printer bursts black toner (particles); a smoking ball of toner arcs across the room onto one player; they go toner-black head to toe (every part, accessory, clothing layer, face, mesh tint; textures cleared) with toner dust coming off them for the day. An intern comes up in the lift, raises a phone, two flashes. Every TV cuts to their headshot on the 2026-10-02 throwback card, darkened under a toner layer, headed **#GRRMONDAYS**, "First day. The printer had been waiting." No banner. |
| ANOTHER MANGO | rolled once a run, day 2+, 45 % a day | the intern stands at the spare desk (not a trader's, not the printer's), saws at a mango for 5 s; it shoots off the desk onto the floor; he asks "Can I get another mango?" in a chat bubble. Eight NPCs who came up to watch (waiter, interns, the two bottle girls, pitchman, SEC agent, bodyguard) laugh for 12 s: bent double / leaning back / staggering, hands on stomachs, with "HAHAHAHA", "he said another" bubbles. The waiter brings a second mango. "Thank you." He starts on it. No banner. |
| REPLY ALL | rolled each day, 50 % | an email appears inside every player's real trading terminal (drawn into `Terminal.get().shell` with Theme's gold box / caption-value rows / ghost pill): FROM a random player, TO ALL STAFF (214), one of 16 scripted lines (never chat text). 5 s later the RECALL; 4 s later somebody else replies all ("unsubscribe"), or IT if solo. Waits up to 60 s for a shut terminal; holds 14 s once seen. No banner. |

Decisions made without the owner (say if wrong):
- **The toner lasts the day** (the plan's "for the day"), and comes off at the
  bell, at run end, on respawn and on leaving — every saved value written
  back, newest first. A one-line change makes it last the run.
- **SUPERSEDED by the integration pass (top entry): the ink is now printer
  CYAN, not near-black.** The original note: a character tinted near-black head to toe
  could be read the wrong way. It is deliberately toner, not skin: charcoal
  (30,30,33), clothes and accessories go the same colour, dust keeps coming
  off, and the TV card is a darkened photo under smudges — no white eyes, no
  cartoon soot face. Please look at it once before publishing.
- Own schedule, not Fortune colour rows: a colour row always telegraphs a
  banner first. Held while Fortune is held quiet (Main wires
  `setOfficeQuietProvider` to `fortune.elapsed < 0`, which is t.quiet()).
- The mango intern STANDS at the desk (no chair at the spare desk).
- Throwback.luau got three optional packet fields (`head`, `foot`, `toner`);
  without them it is the old card.

Dev panel: SCENES · THE OFFICE — GRR MONDAYS (on you), WIPE THE TONER OFF,
ANOTHER MANGO, REPLY ALL (from you).

Blender TODOs (Parts now): the mango (MNG_Mango, sphere-mesh Parts), the
knife (MNG_Knife), the photographer's phone (GRR_Phone), the toner cloud
ball (GRR_Toner).

**Tested in Studio 2026-10-03, suite `OfficeComedy` 6/6 green** (49.8 s):
GRR 16/16 parts near-black (brightest luminance 0.118), photographed from
4.7 studs, #GRRMONDAYS toner packet, every saved value back at the bell (0
diffs), record dropped on respawn; MANGO 8 laughing for 12.1 s, waists bent
57/38/23 deg by kind, 8/8 hands on the stomach (measured), the second mango;
REPLY ALL mail + recall + reply, no banner in any of them. Client, by probe:
the email card builds inside the real terminal, every label fits (17-21 px);
the TV card shows #GRRMONDAYS with the toner layer and darkened headshot;
TextChatService bubbles are on and DisplayBubble accepts. Not looked at with
eyes (screen_capture does not work): how the poses and the toner READ.

Known limits: a Pranks costume applied while tonered rebuilds the body from
a description and can undo part of the tint (new parts are re-tinted, the
restore skips parts that are gone). SurfaceAppearance tint is attempted with
a pcall (`Color`); if the engine refuses, a SurfaceAppearance accessory keeps
its texture.

---

## 2026-10-03 — lane D1: THE SNAP, THE MONEY BELT, THE PUMP

Three LARP stunts (Cash, `kind = "stunt"`, once a day) in
`Services/StuntsFlex`, installed by a guarded block at the end of
`Stunts.luau` like StuntsMemes. It wraps `_perform`, `_clearMemes`,
`_stepMemes`, `_memesLeaving` (and `_endEdit`/`_endGlow`, so an edit ending
cannot switch off a storm still raining); adds its ids to `STUNT_IDS` and
palettes `storm` / `pump` to `SHOW_COLOURS`. Client: `StuntsFlex.client`
(lightning flicker), a `storm` row in Stunts.client's WASHES. Config:
`-- OCT3 LANE D1` block. Dev panel: three rows in STUNTS. Suite
`Dev/Tests/StuntsFlex`: **5/5 green in Studio** (75 s).

| event | price | banner? | what happens (measured) |
|---|---|---|---|
| THE SNAP | 36,000 | no | a navy/gold platform behind your desk lifts you 3.3 studs (Config 4; cut down to fit under the 12-stud ceiling with a 6.2-stud avatar) under a flat storm cloud on the ceiling: the sprinkler's rain, lightning bolts + a room flicker, the storm lasers and wash. Snaps at 4/6.6/9.2/11.8 s: PINSTRIPE, GREY, BLACK TIE, then GOLD (no clothing, gold body colours, Foil, part-built gold lapels). 3 interns film it with phones held up. A floor sign: THE STORM WAS RENTED. / RETURN BY 5PM. You come down where you were; the gold suit stays on till the bell. |
| THE MONEY BELT | 26,000 | yes: THE DEPOSIT HAS ARRIVED / Switzerland was closed. | an intern wrapped in bill-coloured shells and 10 stacks waddles from the lift at 3.00 studs/s rolling ±0.20 rad, peels the stacks onto your desk one at a time (all land on the desk top), gold lasers + wash while he does, then walks off unwrapped. Every stack says PROP on three faces (SurfaceGui, Scale). The pile stays till the bell. |
| THE PUMP | 30,000 | no | a gym bro (NPC_HypeMan, sign hidden, sweatband) walks over; you and he plank and push-up behind your chair (8 push-ups in the test). A board over the desk shows `$<YOURNAME>` rallying +60..140% over 12-22 s; your arms thicken with it (X/Z only; measured 1.19 -> 1.78 wide at price 159, length unchanged, shoulder/elbow gaps 0.000). It dumps to -35%: lasers go red, air puffs off the arms, the arms go back to EXACTLY their old Size (tested `==`), you stand up. The sad chart stays till the bell. |

Decisions:
- **THE PUMP's ticker is not a market ticker.** The brief suggested moving a
  price through the market APIs; a Cash stunt that moves a tradable price
  breaks DESIGN §10a rule 3 (cosmetics never touch the market) and rule 5 (the
  buyer knows a rally is coming). It lives on the board only, labelled NOT A
  REAL TICKER.
- The plank angle is clamped to 10-28°: on the test avatar straight arms only
  reach the floor at 49.5°. On long-armed avatars the hands sink a little into
  the floor at the top of the push-up. Elbows are not bent.
- Sounds left as owner slots, 0 = silent: `FLEX.SNAP.THUNDER_ID`,
  `FLEX.THE_PUMP.HISS_ID` (verify with PreloadAsync + TimeLength > 0).

Unverified (not measurable through the MCP): how any of it LOOKS (the suits
on other avatars, the cloud, the plank, the mummy); the client lightning
flicker and wash; R6 bodies; two stunts on the floor at once.

Blender TODOs (Parts now): the storm cloud, the snap platform, the rented-storm
sign, the interns' phones, the cash stacks + mummy wrap (a real money-belt
mesh), the gold lapels, the ticker board, the gym bro's sweatband.

## 2026-10-03 — lane A: RAGDOLL, THE CRAWL, BULLET TIME, THE SNEEZE

The slapstick body lane. All four are NATURAL: no top banner anywhere (the
only text is a toast to the person who drank the can, "IT WAS FROM 2019.").

| event | trigger | what happens |
|---|---|---|
| BULLET TIME | a liquidation (Trade -> `trade:onClosed` -> `Bodies:onTradeClosed`) | the liquidated player's camera orbits them for 3.4 s (210 degrees, a slow push-in, desaturated green grade, the terminal hidden for those seconds) while their red loss numbers (the liquidation, -100%, today's other losses) fly past them like bullets. Everybody sees the numbers; only they get the camera. They do not dodge. |
| RAGDOLL | straight after BULLET TIME | limp: every body joint off, ball sockets on (the catalog rigs' own sockets reused, new ones made for Motor6D bodies), out of the chair forward with the head going back, light slippery limbs. Two interns come out of the lift, take an ankle each on a rope, and drag them along a planned path to the lift, then go back up. They get up 1 s later. They can trade from the floor the whole time. |
| THE CRAWL | the free vending machine: one vend in VEND_CHANCE (0.15) is an expired energy drink, a lime-green can, prompt "DRINK IT / ENERGY DRINK · BEST BEFORE 2019" | 30 s face down, head first, low (root joint pitched -90 degrees, HipHeight dropped), WalkSpeed 4, no jump: the walk animation becomes a crawl. Teammates get PICK UP (hidden from the crawler): over the shoulder, PUT DOWN, or 15 s. |
| THE SNEEZE | 60 % of trading days, once, at a random 20-80 % of the day; never while the test runner runs | an NPC near a desk (40 %) or a player (one at a desk if anyone is) leans back twice and jerks forward; the loose props on the desk tops within 10 studs and 8 papers blow with real physics; frozen where they landed after 4 s; put back exactly at the bell. Sound: `Config.SOUNDS.SNEEZE_ID` (0 = silent). |

The API for other lanes (C2's fire drill etc.), documented at the top of
`Services/Bodies.luau`: `require(Services.Bodies):ragdoll(target, seconds, opts?)`,
`:unragdoll`, `:isRagdolled`, `:ragdollHold` — the module is its own
singleton, so no wiring is needed. Target = a Player, a username, or any rig
Model (NPC catalog rigs with AnimationConstraint joints, Motor6D R15 and R6).

Files: `Services/Bodies.luau` (new), `client/Bodies.client.luau` (new),
`shared/BulletTime.luau` (new, the pure plan both sides use),
`Dev/Tests/Bodies.luau` (new). Shared edits, all labelled OCT3 lane A:
Config (`Config.BODIES`, `Config.SOUNDS.SNEEZE_ID = 0`), Main (one guarded
block after the dev panel), Interactables (`setSnackHooks`: a vend hook and
an eat hook, nothing else), Interact.client (a known prompt kind may carry its
own words via BSPromptAction/BSPromptObject), DevPanel (PRANKS · BODIES).

Restores: ragdolls (joints, sockets, collisions, physical properties,
humanoid flags, network owner, standing up), crawls (only what is still ours
— a costume re-applied since keeps its own HipHeight), carries and the
sneeze's props at the bell, on respawn, on leaving and at run end
(`clearAll` on any phase that is not TRADING). LIQUIDATION FACE is
untouched: Pranks hears the same close on its own listener.

Decisions made without the owner:
- the sneeze is scheduled by Bodies itself, not as a Fortune colour row:
  colour rows always draw a telegraph banner, and the sneeze must not.
- the expired drink is only on the FREE machine (E). The Robux snack panel
  sells exactly the snack you pressed; it never sells you a bad one.
- random rolls (the sneeze, the can, the liquidation beat) stay off while the
  test runner is running, so other suites never get a body dragged off
  mid-measurement. The Bodies suite turns them on for itself (`testMode`).

**Run in Studio, 2026-10-03: `Bodies` 7 / 7** (Broke Street, Play, one player
on a catalog R15 avatar — AnimationConstraint + BallSocket joints, the
sockets already enabled at rest). Numbers from the run:
- intern: 14/14 body joints off (12 of the rig's own sockets reused), head
  2.01 -> 0.37 in 1.6 s, lowest part 0.2 below the floor line (meshes);
  every joint / part / humanoid flag identical after; upright again.
- player: out of the chair, 4.95 studs from the seat after 1.2 s; every limb
  server-owned while limp; identical after; owned by the player again; standing.
- liquidation (real `openPosition` + `closePosition(id, true)`): bullet time
  packet to that player (-$1,000, -100%), limp only after it, two interns,
  an ankle each, the body ended **3.46 studs from the lift**, up again,
  LIQUIDATION FACE still on.
- crawl: lower torso up.Y -0.18 (lying), HipHeight 0.61, no jump, carried
  1.56 studs above an intern's head, put down, everything identical after.
- sneeze: 3 props (calculator, fan, mouse: 27 parts) + 8 papers, all
  BS_Actors, all frozen above the floor, every part back exactly at the bell.
- BULLET TIME client cleanup, read in the Client datamodel: camera Custom /
  subject Humanoid again, grade gone, numbers gone, terminal back to what it was.

Three things the first runs caught (fixed): the player's own client re-sat
the limp body in the chair the instant the weld went (the seat is now
Disabled while limp, and Seated is off on both sides); the limbs went back to
the client a step after the joints let go, so the ropes were slack (the
server re-claims every limb while limp); a humanoid walk cannot pull a body
round a desk (the interns are now hauled like the chimp, anchored, walk
animation playing).

Unverified (wants the owner's eyes):
- BULLET TIME's framing: the orbit is bound to the render step, which never
  fires under the MCP. The plan (timings, numbers' paths, camera distance,
  210 degrees) is tested; the cleanup ran through the safety timer, not the
  render-step path.
- how funny the drag looks: legs up at hand height, back sliding. The interns
  glide on an anchored root with the walk animation; feet may skate a little.
- the crawl reads as a crawl: the walk animation on a body pitched 90 degrees.
  Chest is 0.41 head-down of level (the waist animation).
- the sneeze wind-up (two leans back, a jerk forward) is a root-joint pose;
  no animation asset. No sound until SNEEZE_ID is supplied.

Blender TODOs (Parts for now):
- 🟡 **SNK_EnergyDrink** — the expired energy drink, a lime-green block with
  "ENERGY / BB 2019" on two faces. Wants a real can (no brand).
- ⚪ **SNZ_Paper** — the sneeze's sheets are flat Parts; fine as they are,
  a slightly curled sheet would sell the flutter.

---

## 2026-10-03 — lane D2: THE MONEY PILE, THE BURN, THE ASSEMBLE SHOT, THE GROUP PHOTO

Built, run in Studio, suite `Spectacle` **8 passed, 0 failed** (Play, 1
player, 59.9 s, no warnings from these modules). Files: `Services/Spectacle`
(pile, assemble, photo; wired in Main behind a guarded block, `svc.spectacle`),
`Services/StuntsSpectacle` (THE BURN, installed into Stunts by a guarded block
that wraps `_perform`/`_clearAll`/`_playerLeaving`/`start` and adds THE_BURN to
STUNT_IDS — no edit to Stunts' if-chain), `client/Spectacle.client`, Config block
`OCT3 LANE D2`, `Dev/Tests/Spectacle`. Dev panel: SCENES · SPECTACLE (four
Studio-only actions) and STUNTS · THE BURN. Three of four have no banner.

| event | what happens | measured |
|---|---|---|
| THE MONEY PILE | some days (45 %, 25-60 % into the day) a forklift (Parts) leaves the lift (doors borrowed if free), drives to the break room, tips a pallet into a stepped heap of CSK_CashStack bricks; the driver (NPC_Plumber) climbs on top and sits looking at it. 1 brick per $2,000 of (Bank + open margin); below the day's opening bank it shrinks by (firm/open)^3. Gone at the bell. | $50k -> 25 bricks; half the open -> 2 bricks (linear would be 13); heap -46.0..-37.9 x, -2.4..5.5 z, driver over the middle 1.06 above the top |
| THE BURN | LARP stunt, `THE_BURN`, Cash 30,000. No roof is reachable (the ceiling slab is the top of the building), so a balcony is built outside the south glass at floor level in line with you; you stand by a pile of PROP stacks and notes (every note says PROP) that burns (Fire x3, flame/ember/smoke emitters, flickering light, notes blackening and curling up), gold lasers into the sky; at 10 s an aerial ladder rises with a firefighter (NPC_Firefighter if lane C2 makes one, else a dressed NPC_Plumber), foam at 14 s, out at 19 s, you are put back inside at 24 s. Banner: "X IS SETTING FIRE TO A PILE OF MONEY / It is prop money. Somebody called the fire department anyway." | out at z -54.55, WalkSpeed 0, 24/24 notes say PROP, ladder rise 1.00, fires 0 after, back < 2 studs from where you were, legs back; the bell also brings you in |
| THE ASSEMBLE SHOT | everybody on the floor at >= $250 day P&L (closes + open) for 1.5 s, once a day, not in the first 20 s or last 15 s: stand-ins (clones) back to back in a ring round the bull, a TIE_Tie on each, wind streaks; every client does a low 220° hero orbit; as it lands every ticker shocks -2 %. | one stand-in + one tie each, on the ring, facing out, no names; exactly one -0.02 per ticker, after the shot not before; not twice; not with somebody down |
| THE GROUP PHOTO | on the REAL bell only (TRADING -> SETTLEMENT; the test harness bell to SHOP does not), everybody on the floor is put in two rows in the lift lobby, anchored, facing an intern behind a tripod camera; the camera cuts to the lens, flash. Stand-ins posed at each player's worst moment (hands on head / face in hand if liquidated / arms up / arms folded) with the worst close as the caption. Everybody is put back. Next PREP the frame hangs on the lobby face of the bank room's east wall (x -25): gold frame, ViewportFrame of the stand-ins, names gold, worst trade white. Two rows of seven; down at LOBBY or a new run. | caption "-$4,200 · BTC 25X LONG", frame at -24.92, 8.20, 45.00, stand-ins in front of the lens, every label TextFits at >= 14 px, released < 1.5 studs from where they were, gallery and store empty after stopRun |

Calls made (nobody to ask):
- There is no break room on the map; the vending-machine corner (x -50..-35,
  z -6..9, measured empty) is it.
- While the test runner is running, the pile roll, the assemble trigger and the
  bell photo are off (`testsRunning` provider) so they cannot land in another
  lane's measurement; Spectacle tests switch them back on.
- The photo teleports players at the bell; anybody anchored, ragdolled,
  PlatformStanding or off the office floor (jail, balcony, preview room) is left
  out. Seated players are unseated and put back standing at their old CFrame.
- The pile borrows the lift doors (`arrest:borrowDoors`) only if no scene has
  them; SetPieces/Stunts' own busy checks do not know about the forklift (4 s).

Unverified (wants eyes / a real client):
- 🟡 The two camera moves (Spectacle.client) are RenderStepped and cannot be
  measured through the MCP: the orbit framing, the lens cut, the flash, the
  tie flapping. The server side of both is measured.
- 🟡 The stand-in poses are joint rotations on the player's R15 Motor6Ds; whether
  "hands on head" reads as hands on head is unlooked-at.
- 🟡 Clothing on stand-ins inside the ViewportFrame; the lighting of the photo.
- 🟡 The balcony from inside: the fire through the glass (CameraBounds pulls the
  camera to the glass for the player out there, as designed).
- ⚪ A 2+ player photo/assemble (only one player in Studio).

Blender TODOs (Parts for now):
- 🟡 **PIL_Forklift** — body, mast, forks, guard, wheels (hero prop).
- 🟡 **BRN_Ladder** — the aerial ladder's bucket and rungs, and the firefighter's
  helmet/coat (or a real NPC_Firefighter in NpcFactory).
- 🟡 **BRN_Deck** — the balcony slab and railings.
- 🟡 **PHO_Tripod** — the photographer's camera and tripod.
- ⚪ **GAL frame** — the gold picture frame.

## 2026-10-03 — lane B: GG FRICKING EZ, BOSS FIGHT, IT'S ME IT'S VERA, THE CHEST THUMP

Built, run in Studio, suite `Mechanics` **10 passed, 0 failed** (Play, 1
player, 42.7 s). Never published.

| event | banner? | what happens |
|---|---|---|
| GG FRICKING EZ | yes (the joke is the banner) | a close of ≥ max($4,000, 8% of quota) puts SAY IT on the terminal's chart for 9 s. Pressed: "[NAME] SAID GG FRICKING EZ / Somebody told them not to say that." Your next position (or the newest you hold) is jinxed for 20 s: 70% (50% once the bull is rubbed) a `market:shock` of 3.5% AGAINST your side lands 4–14 s in; otherwise a gold EZ crown (Parts, welded to the head) until the bell. Once a day per player. |
| BOSS FIGHT | no — your screen only | a position whose loss reaches 60% of its collateral calls the margin. Bar on the overlay (above the terminal): MARGIN CALL, HP = real deficit = loss / 0.5 − collateral (what you would post to get back to maintenance). Price recovering, closing, or ADD MARGIN (a third of max HP, from the shared Bank, into the position) hit it with floating numbers. HP 0: "MARGIN CALL HAS BEEN DEFEATED / It will be back." Liquidated: "THE MARGIN CALL TOOK THE POSITION / It does not get tired." |
| IT'S ME, IT'S VERA | no — inside the real terminal | an original smiley yellow face on the terminal shell's bottom-left corner. Hello at 15 s, tips at ~60/140/215 s: x5 (right 60%), "Consider 100x" (50%), then the face goes wrong (long black eyes, too-wide grin, soured yellow, tilt, shudder) and she says "It's me." / "It's VERA." before the last tip. FOLLOW opens the real position (5% of the Bank down the stake ladder, leverage cut to the margin tier) and 6 s later the ticker is shocked 2/3/4% her way or the other way; +15% to her odds with the bull. "Consider taking profit on X." only when it is true. |
| THE CHEST THUMP | no own banner (HOT_HAND has one) | the body of the existing HOT_HAND row ("THE FLOOR IS CHANTING"): on its telegraph the mentor (NPC_Pitchman) comes up the lift and thumps; every player gets 8 beats (THUMP button or T). If 60% of the floor keeps 5 of 8 (judged on the server clock), 10 s of "nobody can miss": a losing close of a position held from before the window books at break-even. Toast either way. |
| PASS_CHANT | — | four emotes: THE CHEST THUMP, THE HUM, THE DESK DRUM, THE BELL. Refused unless `purchases:ownsPass(PASS_CHANT)` (or the Studio-only dev grant). A gold "THE CHANT  T" pill bottom-left appears only for owners. **`Config.PURCHASES.DELIVERS.PASS_CHANT` flipped to true** (in the lane B Config block) — all four exist and are gated; it still needs a real pass id to go on sale. |

Files: `Services/Mechanics.luau`, `Services/MechanicsEmotes.luau`,
`shared/EmotePoses.luau`, `client/Mechanics.client.luau`,
`client/UI/BossBar.luau`, `client/UI/Vera.luau`, `client/UI/ChantPad.luau`,
`Dev/Tests/Mechanics.luau`. Shared edits: Config (`-- OCT3 LANE B` block),
Main (one guarded block after the pranks' onClosed), Trade (two labelled
`OCT3 LANE B` additions: a position's `topUp` counts as collateral for
liquidation and comes back on close; `mods.noMiss` books a loss at 0 and
marks `closed.noMiss`). Own remote `Remotes.MechanicsEvent`, created by the
service (Remotes.luau untouched). Dev panel: no tab — EVENTS (GG, BOSS FIGHT,
VERA: NEXT TIP, THE CHEST THUMP), STUNTS (the four emotes), DATA (THE CHANT
PASS (FREE)), registered from Mechanics:registerDevActions.

Learned (worth keeping): **on the new-joint catalog bodies (the owner's
avatar, every NpcFactory rig) a turned `Attachment0` is turned straight back
by the Animator**, which solves Transform against the original frames —
measured: fist moved 0.2 studs instead of 2. And a `Transform` written on
one machine is not seen on any other (tracks replicate, transforms do not).
So emotes write `Transform` on `PreSimulation`, on EVERY client (the server
broadcasts the emote; it also drives NPCs itself and keeps the beat and the
sounds). Interactables' pen arm and Stunts' `poseArms` use the Attachment0
way and are probably invisible on catalog rigs while an idle plays — not
checked, not mine.

Measured: mentor fist 0.10 studs from his chest (server); the owner's
character in the Client datamodel: thump fist 0.48 from the chest surface,
the hum moves both hands ~2.4 studs, drum 3.5, bell 3.95. UI at 1393x841
(Client): BossBar title 32 px, DEFICIT 16, HP 24, ADD MARGIN 18, hint 17,
hit numbers 24/15; VERA face 84 px, bubble 418x118, label 15, line 19 (a
36-character line fits), FOLLOW / NO THANKS 17; SAY IT card 279x101,
kicker 16, button 24; beat card 418x130, kicker 15, head 24, THUMP 20,
pips 16 px; THE CHANT pill 17. All TextFits = true, nothing under 14.

Unverified / open:
- 🟡 Nobody has LOOKED at any of it (screen_capture does not work); VERA's
  smile is a clipped ring and the wrong-face is tweens — measured, not seen.
- 🟡 The GG card on the terminal chart (shown when the terminal is open)
  was measured only on the overlay; on the chart it is 0.3 x 0.19 of the
  chart, under the trade splash.
- 🟡 The BossBar sits at y 0.128..0.258 and can overlap the house toast
  strip (Alerts, y 180..222 logical) when both are up.
- 🟡 A player who joins mid-emote does not see it (the drive packet is not
  re-sent).
- ⚪ Sounds: thump/drum fall back to a slowed `SOUNDS.DESK_FLIP`; the hum
  and the bell play nothing until the owner supplies
  `Config.MECHANICS.CHANT.HUM_ID` / `BELL_ID` (never the lift DING).
- ⚪ Copy call: the brief's "Somebody told him not to say that." is
  "...told them..." — a player's gender is unknown (same reason the courier
  lost her pronoun).
- ⚪ "At lunch": the chant rides HOT_HAND, which Fortune rolls at any time
  of day, not specifically at MIDDAY.
- ⚪ Blender TODOs: the EZ crown (12 band segments, 6 points, an EZ plate).

### ⚪ A jailed player cannot see the floor they are missing  *(downgraded)*
`Workspace.BrokeStreet_Jail`. DESIGN.md §8 imagined watching your teammates
trade without you. **Andrew has since scoped the jail down** (2026-09-27):
the room exists only to stage the mugshot shot of whoever got caught, and is
not meant to be a place with things to do. So this is a nice-to-have, not a
design hole. If it is ever wanted, it is a client-side camera handler driven by
a beat from `ArrestStaging`.

---

## 2026-10-03 — lane C2: FIRE DRILL, THE HR MEETING, THE ELEVATOR

All three built, all three banner-free (no Fortune rows: a Fortune telegraph
is a banner). `Services/OfficeDrills` is an extension of SetPieces (guarded
install block at the end of SetPieces.luau), client half
`client/OfficeDrills.client.luau`, suite `Dev/Tests/OfficeDrills`.
**Suite run in Studio: 8 / 8 (128.7 s).**

- ✅ **FIRE DRILL** — strobes (client: red ColorCorrection pulse + six local
  neon beacons, red / dark / white / dark at 0.22 s). After GRACE (12 s)
  anyone still at a terminal (seated, or within 7 studs of a "Your PC"
  monitor, and not within 12 of the lift) is picked up by a firefighter and
  carried across his shoulders to the lift. Measured: 1.90 studs above his
  root (range 1.86..1.94 over the walk), lying across (1.00), face down,
  0.17 off his axis; an order opened mid-carry; put down 5.4 studs from the
  doors on their feet, WalkSpeed / jump / anchoring back; 52 trail points,
  none over a desk top (the carry plans on a 3.0-wide nav grid, then 1.6).
  Text: one toast to the carried player, "YOU HAVE BEEN EVACUATED."
- ✅ **THE HR MEETING** — a temporary glass room (10 x 10, glass 0.6
  transparent, solid walls, sliding door, HUMAN RESOURCES on the header)
  built on the open floor between the bank room and the lift (measured at
  (-15, 25), door facing the floor), removed when HR leaves. HR (HR_Rep, the
  slim Woman body) walks the victim in (leash, the arrest's escort pattern),
  door shuts, she gestures with both arms and sways for 20 s (85 arm frames
  in a 7 s test), a gold "I WAS HEARD" sticker goes on their chest (stays
  till the bell), door opens, everyone gets the toast "IT WENT WELL."
  Audio parked: nothing plays; the glass is soundproof in spirit.
- ✅ **THE ELEVATOR** — the boss (NPC_Boss, black pinstripe) comes out,
  stands beside one player, walks them to the doors; they vanish at the door
  line into a lift car built off the map at (-220, 0, 0) (steel, handrail,
  floor indicator counting up). 10 s of nothing, the client camera holds on
  the two of them, he turns his head at the end, toast "Good talk.", they
  come back out of the lift alone (0.00 studs from the door spot). The bell
  mid-ride puts them back on the floor (tested).
- How players are moved: anchored root placed every Heartbeat (the arrest
  escort's pattern), released at the bell (`_clearStage` wrapper, before the
  rigs are destroyed), on respawn, on leave, and by a per-hold watchdog.
- Schedule: each trading day rolls its own (Config.OFFICE_DRILLS.SCHEDULE:
  chance 0.22 / 0.28 / 0.28, at most 1 a day, 30 s in .. 50 s before the
  bell); never on a test's frozen day, held while Fortune is held quiet
  (Main wires `setDrillQuietProvider`, `setDrillTrade`).
- Dev panel: SCENES · THE OFFICE — FIRE DRILL, THE HR MEETING, THE ELEVATOR.
- NPCs: FIR_Firefighter, HR_Rep, NPC_Boss built at boot from Config.NPC_LOOK
  ids into ServerStorage.SetPieces (fallbacks NPC_Plumber / SEC_Agent /
  NPC_Bodyguard if a build fails).

Unverified: the elevator's camera hold and the strobes' look (client,
RenderStepped / lighting — cannot be measured through the MCP); how a rigid
body across the shoulders reads (Lane A's `Bodies:ragdoll` was not used —
a limp carry would sell it; worth trying once it lands); the ride's
"silence" is visual only (no audio is ducked); others see the victim and
the boss vanish at the open lift doors.

Blender TODOs (Parts for now):
- 🟡 **FIR_Firefighter outfit** — no firefighter catalog ids exist in
  Config.NPC_LOOK: a khaki-painted body, a sphere helmet, brim and shield,
  reflective bands. Wants a real turnout coat / helmet (catalog or Blender).
- 🟡 **HR_GlassRoom** — glass panels, navy posts and rails, a table, tissues.
- 🟡 **ELV_Car** — the lift car interior (walls, doors, rail, indicator).
- ⚪ **HR_Sticker** — a gold disc with a SurfaceGui.

---

## 2026-10-02 — new events from this month's memes

The brief: "come up with ideas that are actually funny, look at memes of the
month on tiktok … that hits gen z and isn't corny". Research, sources and the
ones left out (6-7, real people, stale formats) are in
`docs/notes/MEMES_2026_09.md`. Eleven events, all built (server, client, Config
rows, dev panel, tests). Nobody says a meme's name; each one is a situation.

✅ **RUN IN STUDIO 2026-10-03 (lane V).** Resynced (created SetPiecesMemes,
StuntsMemes, UI/Throwback, Dev/Tests/Memes as expected; PropLibrary still 71
models). First run of `Memes | Purchases | Config | Pranks | Scenes | Stunts`:
**80 passed, 2 failed** of 82 (580 s). Both failures were real bugs, fixed:
- THINGS TO SAY: the flipchart's tilted legs sank 0.09 into the floor (centre
  2.6 with a 6 deg tilt puts the lowest corner at -0.09). Legs now 2.69 / back
  leg 2.54, so the feet rest on it.
- SPOOKY SEASON: pumpkins went into the monitors and keyboards. `_deskSpot`
  measured NO clear patch on any of the four traders' desks (monitor,
  keyboard, phone, fan, calculator, mouse; the free gap between monitor and
  calculator is 1.45 studs, the pumpkin 1.30 plus margin) and the scene
  ignored the `clear` flag. Now: full size, then 0.8, then 0.65, else skip
  the desk. Measured: 6 pumpkins, the two spare desks full size, the four
  traders' desks at 0.65 (0.85 wide), no overlaps.
Second run (Memes only) found a TEST bug, fixed: the cuffs test measured the
floor under hand 1 for both cuffs; cuff 2 had correctly come to rest on the
1-stud SpawnLocation pad (Y 1.13). It now measures the floor under each cuff.
Final run, with every lane's code resynced: `Memes | Purchases | Config |
Pranks` **48 passed, 0 failed** (210 s). Scenes and Stunts were green in the
first run (before the other lanes' modules were in) and were not re-run.

Measured (Play, 1393x841):
- LONG AND NARROW: height 6.27 -> 9.37, UpperTorso width 1.89 -> 0.85 (0.45x)
  on the catalog body. STRETCHED does thin it.
- CUFFS: officer stops 3.1-3.25 studs away. RACCOON pace 5.91 / 5.94 at a
  test speed of 6 (both legs). GLOW UP: fan intern 3.40 studs ahead, shades
  at head-local Z -0.88. EDIT: 8 cuts in the first ~2 s.
- Pumpkins: all six faces (core -> eyes, flat) point at FLOOR_CENTRE, dot 1.00.
- GLOW UP fan: the FAN_DeskFan model's LookVector points at the player (dot
  1.00) and its blades/cage sit at local Z -0.12..-0.15 (in front), the cord
  at +0.42 (behind): it blows at the player's face, as intended.
- THROWBACK TV card (SurfaceGui 420x232, 44 px/stud, TV 9.56 studs wide):
  headline 46 px, caption lines ~30 px, tag 22 px, footer was 13 px (about
  9 px on screen from the nearest desk, 28 studs, FOV 55). Footer bar now
  0.14 tall with TODAY'S LEDGER: 26 px (about 17 px from 28 studs). From the
  far desks (74-76 studs) every line on that TV is under 14 px on screen
  except the headline; that is the TV's size, not this card. Headshot loads
  (IsLoaded true on the second show).
- Still open: the RACCOON sits on a traders' desk with `seatClear = false`
  (same full desktop; he is 1.35 x 3.47 studs with the tail) so he overlaps
  the monitor/keyboard. The test does not assert it; not fixed. Fix idea: perch
  him on the keyboard, or a spot on the desk edge facing the player.

| event | kind | meme | what happens |
|---|---|---|---|
| LONG AND NARROW | prank (`PRANK_LONG_NARROW`, Pranks) | Chile's shape memes, no country named | somebody is made 1.7x tall and 0.45x wide (new `STRETCHED` costume) for 60 s. "X HAS COME IN LONG AND NARROW / They came in like that. Nobody is to mention it." then "X IS BACK TO THE USUAL SHAPE / It was a phase." |
| THE CUFFS | prank (`CUFFS`, SetPiecesMemes) | SpongeBob's oversized handcuffs, revived in September | an officer comes up, walks to somebody, cuffs both wrists in cuffs four sizes too big; 4 s later they slide off onto the floor and lie there till the bell. "COMPLIANCE HAS DETAINED X / The cuffs are a size XXL." then "X HAS WALKED OUT OF THE CUFFS / Compliance is ordering a smaller size." |
| THE RACCOON | prank (`RACCOON`, SetPiecesMemes) | Jimothy (short, round, unbothered walk) | a raccoon on long thin legs waddles from the lift to somebody's desk at 3 studs/s, hops up and sits. SHOO makes him leave at the same 3 studs/s; a second SHOO toasts "HE HAS NOT SPED UP." |
| POLYESTER RALLY | market (`Config.EVENTS`, tier 1) | "polyester": looks expensive, is cheap | one ticker +9 %, then a 140 % retrace (ends -3.6 %). "A MAN WITH A RING LIGHT HAS MENTIONED BTC" / "POLYESTER RALLY — BTC LOOKS EXPENSIVE" / "BTC HAS BEEN WASHED. IT SHRANK." |
| COSTUME SEASON | market (tier 0) | Halloween pulled forward a month | BNN +10 %, keeps +7 %. "EVERYBODY IS GOING AS A BANANA. BNN IS SOLD OUT" |
| TEXT FROM A | market, Fortune kind `tip` (curse pool, tier 1) | "Text From A" | UNKNOWN NUMBER: `"OIL IS GOING DOWN. -A"`. 9 s later OIL moves 6 % one way or the other. A is right 50 % of the time, 75 % once the bull is rubbed today (bull = luck on a two-sided event). End beat "A WAS RIGHT ABOUT OIL / A has not been in touch since." or "A WAS WRONG ABOUT OIL / A has changed their number." |
| THINGS TO SAY | office scene (SetPiecesMemes) | the "Things to Say" hustle lists | NPC_Pitchman and four interns come up; a flipchart on a clear patch of floor: THINGS TO SAY TO YOUR RISK MANAGER, … TO THE SEC, … AFTER A MARGIN CALL, … TO YOUR LANDLORD, … IN YOUR REVIEW, a page every 7 s, 42 s. "THE MENTOR HAS PACKED UP / He has invoiced the firm for the interns' time." |
| SPOOKY SEASON | office scene (SetPiecesMemes + SetPieceFX `spooky`) | early Halloween + the roaming scare-actor memes | a lit pumpkin on up to six desks, an orange wash, and a ghost (an intern under a sheet, his own body invisible) who walks up behind each player in turn and stands there 6 s. 50 s. |
| WHAT I LOOKED LIKE WHEN | office scene (SetPiecesMemes + `UI/Throwback` on the TV) | "What I Looked Like When" | the TV cuts to a player's avatar headshot (a pinned photo card) under WHAT I LOOKED LIKE WHEN, captioned from their worst close today: "I went 25x long on BTC and lost $4,200." (liquidated: "…and they took it off me."; only wins: "I made $12,500 on STONK and told everybody."; none: "I said I would only watch today.") 11 s. Banner "X IS ON THE TV / Look up." |
| THE EDIT | LARP stunt (`THE_EDIT`, 24,000, StuntsMemes) | the polyester edit | you stand still (WalkSpeed 0, put back after / at the bell / on leaving) while a curved wall of seven gold-framed screens behind you cuts every 0.22 s between your name, NO LOSSES, x100, the tickers and your real day; neon lasers and the neon wash. "X HAS COMMISSIONED AN EDIT / It is 100% polyester." 15 s. |
| THE GLOW UP | LARP stunt (`GLOW_UP`, 34,000, StuntsMemes) | Gucci Morty / suddenly the coolest person in the room | shades on your face, a gold sparkle aura and light, a gold laser show that follows you, the gold wash, and an intern walking backwards 3.4 studs in front of you holding a desk fan at your face. "X HAS HAD A GLOW UP / The aura is rented. It goes back at five." 45 s. |

How it is built:
- SetPieces and Stunts each got an EXTENSION module
  (`Services/SetPiecesMemes`, `Services/StuntsMemes`), installed by the last
  lines of the host file and handed the helpers it keeps local. Not new
  services: same bell, same tokens, same folders, same light show. Guarded:
  a failure warns and every older scene / stunt still works.
- Config: one block, `-- EVENTS BATCH (2026-10-02)`, before `return Config`.
  Fortune's land tint now honours a row's own `tint` (no existing row has
  one). New: `Events:fireNow(id)`, `Fortune:setShockHandler` (Main wires it
  to market:shock), `SetPieces:setDayTradesProvider` (Main: round.dayTrades).
- Restores: the costume through Pranks' stack (bell, respawn, leave, run end);
  the cuffs, raccoon, chart, pumpkins in SetPieces' tracked dressing (the
  bell); the ghost / officer / mentor are actors (the bell); the edit's
  WalkSpeed and the glow up's shades/fan through `Stunts:_clearAll` and
  `_playerLeaving` (a respawn ends the glow up); the orange wash and the TV
  card on the bell's `clearFx`.
- Dev panel: SCENES · THIS MONTH (cuffs, raccoon, shoo, things to say,
  spooky, throwback; victims are you), STUNTS (THE EDIT, THE GLOW UP),
  PRANKS (LONG AND NARROW). The rows also list themselves under EVENTS. No tab.
- Tests: new suite `Memes` (12 tests: the rows, then one per event, each
  measuring the real thing — heights, hub-to-hand distances, cuffs on the
  floor, the raccoon's pace on both legs, flipchart text fitting its pad,
  ghost-behind-you distance, the exact shocks the market was sent, WalkSpeed
  back). Run 2026-10-03: 12/12 after the fixes above.

Unverified beyond that: answered 2026-10-03 (see the measured list above):
STRETCHED thins the catalog body (torso 0.45x), the fan blows at the player,
the pumpkins face the room centre, the TV card measured. Still only by eye:
how any of it LOOKS (screen_capture does not work).

Blender TODOs (Parts for now; the owner prefers Blender hero props):
- 🟡 **RCN_Raccoon** — spheres and cylinders. The joke is the short round
  body on long thin legs; a proper mesh would sell it.
- 🟡 **SPK_Pumpkin** — four sphere ribs and neon eyes.
- 🟡 **TTS_Flipchart** — easel and pad (the page text is a SurfaceGui; keep it).
- 🟡 **CUF_Cuffs** — the oversized cuffs (12 segments a ring, a rope chain).
- ⚪ the ghost's sheet (cylinder + sphere cap) and THE EDIT's screen wall.

---

## 2026-10-02 — the shop takes Robux

The purchase plumbing from MONETIZATION_PROPOSAL §2.4, finished. Every id in
`Config.ROBUX` is still 0, so all of it is inert today; pasting a real id
(docs/notes/MONETIZATION_SETUP.md §3) is the whole switch-on.

- ✅ **`Services/Purchases.luau`** (new). The only `ProcessReceipt` in the game.
  Idempotent: same PurchaseId in flight -> NotProcessedYet; buyer not in the
  server, or profile not loaded within 10 s -> NotProcessedYet; PurchaseId
  already in the profile -> write, then Granted, with NO second grant; else
  grant, record the PurchaseId, write the profile synchronously, and only a
  successful write answers PurchaseGranted. `UserOwnsGamePassAsync` retried
  3x, "owns" cached for the session, "does not own" for 60 s, flipped by
  `PromptGamePassPurchaseFinished`. Wired in Main through providers (it
  requires no sibling).
- ✅ **`Save`**: `profile.receipts` (PurchaseId -> time, newest 100, persisted),
  `hasReceipt` / `recordReceipt` / `commit` (synchronous durable write;
  false on __noSave, handed-off, or in-memory live) / `grantCosmetics`.
- ✅ **What each row gives**: the bundle unlocks its three Cash items
  (re-checked every join); the snack is a Tool of the button you pressed,
  click to eat (`Interactables:giveSnack`); the round hands every player a
  bottle, kept as a gift even under enforcement (`Interactables:giveRound`),
  and fires the existing PA banner ("A ROUND FOR THE FLOOR / BOUGHT BY X").
- ⚠️ **Five of the six passes describe content that is not built** (the corner
  desk, four suits, the gold gun finish, the emotes, the loadouts).
  `Config.PURCHASES.DELIVERS` keeps them NOT YET even with a real id, so a
  pass can never be sold that delivers nothing. Only create the bundle, the
  snack and the round now. This is the one place "a real id makes the row
  live" does not hold, on purpose.
- ✅ **Menu shop**: a live pass's chip reads BUY · R$ in gold (the chip is the
  button) and OWNED once bought (PurchaseQuery on the first loaded profile,
  PurchaseUpdate after). Products read ON THE FLOOR: they are sold at the
  vending machine, where they land.
- ✅ **The floor**: `Purchases.client` + `UI/MachinePanel` (ShopKit's header and
  cards, six labelled snack buttons, Scale layout on the 760 canvas). F on
  the vending machine, PAY WITH ROBUX; E still gives the free snack. No prompt
  is built while nothing is on sale.
- ✅ **§4 switch**: `ENFORCE_COSMETIC_OWNERSHIP` still false. The check is now
  Cash tier OR Robux tier, and `Config.cosmeticOwnershipEnforced()` turns it on
  by itself when every pass has a real id.
- ✅ **Compliance asserts** added at boot: no row sells Cash or a multiplier;
  a developer product may not carry permanent `contents`; every row has a
  DELIVERS entry. Verified offline in lune: the real Config loads, every row
  is off sale at id 0, a snack id makes it live, a Wardrobe id does not, all
  six pass ids flip enforcement on.
- ✅ **Dev panel**, no new tab: INFO -> ROBUX STATUS, DATA -> A ROUND FOR THE
  FLOOR (FREE) / A SNACK FROM THE MACHINE (FREE) (Studio only, the real
  delivery, no receipt).
- ✅ **Suite `Dev/Tests/Purchases`** (10 tests): fake receipts, a duplicate
  PurchaseId granted once, concurrent copy deferred, player gone / profile
  never loads -> NotProcessedYet, failed save -> NotProcessedYet then a
  write-only retry, id 0 / unknown / undelivered rows refused, a grant that
  errors records nothing, pass cache + retry + TTL + purchase flip, snack
  choice, the live compliance read, and the two deliveries on a real player.
- ✅ **RUN IN STUDIO 2026-10-03 (lane V).** Suite `Purchases` **10/10** on
  the first run and again after every lane's code was resynced. Boot line:
  `on sale [] · delivers but no id [BUNDLE_SIGNING_BONUS, PROD_SNACK,
  PROD_ROUND]`. Measured at 1393x841 (menu canvas UIScale 1.1066):
  - Shop chips (123x44 px): BUY · R$ 62x15 px, OWNED 46x16, **ON THE FLOOR
    99x15 in its 112 px label: fits**, NOT YET 57x15, value 18 px. No change.
  - Vending machine panel (built by hand in the client; it is not built while
    nothing is on sale): UIScale 1.107, shell 780x622 px; 25 labels, smallest
    15 px, none overflowing (snack buttons 17 px in 234x50, card copy 15 px,
    status 16 px, CLOSE 17 px). No change.
  - The real F prompt, PromptProductPurchase and a real receipt remain
    unverified: every id is 0.
- `tools/create_products.py` written and NOT run (plan-only without
  `--create`; the Open Cloud endpoint/field names want checking on first use).

---

## 2026-10-01 (later) — the tutorial becomes a film

Her brief: on load it is as if the main screen is not there; black fades up
on your character walking to the computer and into the screen; then the
lesson; then a cut to some stupid event; then black, as before.
`UI/TutorialFilm` (new) does the film around `UI/Tutorial`'s lesson:

- ✅ **No menu first.** MenuController keeps the first menu hidden until the
  profile is known (or 6 s): a first-run profile goes straight into the
  tutorial and the menu is never on (measured, every frame from the probe's
  start: never on). It comes back after, and its camera is re-locked.
- ✅ **The walk-on.** A LOCAL copy of your own avatar (nobody else sees it)
  comes out of the lift (the doors slide open locally and are put back) and
  walks to the nearest desk whose screen faces the lift (TraderStation_4),
  letterboxed, "9:29 AM / Your first day at the firm." Measured: lift
  (1, 48) to the desk (20, -7) in ~5.5 s, soles at y -0.02, the straight
  line clear of furniture. Over the shoulder, a push into the CRT, a navy
  flash, and the real terminal is there (~10 s from black).
- ✅ **The lesson** unchanged, then a flash back out of the screen.
- ✅ **THE INTERNS** ("THE INTERNS HAVE BEEN LET OUT / Nobody let them out."):
  the lift opens, six interns (published to the client by Main once
  NpcFactory has built them: ReplicatedStorage.SetPieceModels.Tutorial,
  3 interns + the pizza box) run 58 studs to you in ~3 s, the first one, with
  the pizza on his head, goes straight into you, you go over backwards
  (measured tilt 88°), the pizza lands on you, the camera looks straight
  down, they run back into the lift. Then WELCOME TO THE FIRM., black, menu.
- Glides, not physics: every body's root is anchored and moved along a
  pathfinder route with its walk animation playing.
- SKIP is on screen for the whole film (its own button while the card is
  not up). After a skip: menu on, your copy gone, menu camera back, the lift
  doors at their original x (2.01 / -0.62), flag saved as 1.
- ✅ **Her notes on a first watch, fixed:** (1) she came out of the lift
  "halfway inside of it" — the lift is a solid block, not a room — so
  nobody starts or ends inside it any more: you start in front of the shut
  doors, the interns appear and vanish at the door line. (2) "my body covers
  almost all of" the screen: you stand BESIDE the chair now (side 2.4 studs)
  and the screen shot is from the far side of the chair, high; every sight
  line from it to the glass's centre and corners reaches the glass, body 3.9
  studs off the line. (3) The last shot was straight down through the chair:
  now from the room side, high, and the lying spot is clear. (4) The push-in
  went to 1 stud from the CRT ("super zoomed in", a wall of candles): it now
  stops at 3.6 studs, 44 deg (the whole 2.65-tall monitor in frame), and the
  monitor's glass GROWS into the terminal: a navy panel laid over the glass
  on screen (its corners through WorldToViewportPoint) expands to exactly
  the terminal's shell in 0.42 s and the terminal is under it when it lands;
  out is the same backwards. No flash, no wait. (5) The 9:29 AM caption no
  longer hangs into the push-in; it fades once you are walking.
- ⚠️ Studio 2026-10-01 began refusing the MCP's `require`, remote fires and
  the BS_Debug hook ("additional values for the Capabilities property"), so
  that run was driven through the real dev panel with keyboard and mouse.
- ⚠️ The CAMERA shots themselves cannot be checked from here: Studio does not
  render (RenderStepped never fires) while it is driven through the MCP, and
  the film's camera is bound to the render step. Everything else above was
  measured; the framing wants her eyes.

---

## 2026-10-01 — the first-run tutorial, and the last four Parts props

Full suite: **123 / 124** (734.5 s). The one failure: Pranks' casual-Friday
test required the blurb to start "It is " and on a real (UTC) Friday it is
"It is, for once, actually Friday." Test fixed; re-run with World, 9 / 9.

- ✅ **The tutorial runs on the REAL trading screen.** Her verdict on a
  look-alike terminal drawn from scratch: "super AI … just reuse the screen we
  have for trading". So `UI/Tutorial` opens a second, private
  `Terminal.new(gui, { demo = true })` fed a fake market (every asset, real
  candle/working shapes), with a gold coach card and a pulsing gold ring over
  the real controls: BANK, QUOTA, the x10 chip, LONG, the position row, its
  CLOSE, then HEAT, then the joke (the firm's cut takes the profit, a fee for
  the fee takes $4, WELCOME TO THE FIRM., fade to black, the menu). SKIP on
  the card at every step. Nothing touches the server.
  Measured, clicked through with the real mouse in a playtest: the ring sits
  6 px round its target; text 18-34 px, nothing under 14; the trade climbs to
  +$1,252 in 3.5 s and holds (+$1,221 after 4 s idle); the real TRADE CLOSED
  splash shows +$1.3K; the bank ends at $49,996; SKIP from mid-film tears it
  all down and the menu comes back.
- ✅ **Nothing else on screen while it runs** (her note, with a screenshot
  showing the HUD's bank / heat panels, the DEV button and the ticker behind
  it): every other ScreenGui under DisplayOrder 1000 is switched off, re-checked
  every frame, and put back as it was; Roblox's chat / player list / backpack
  likewise; and a navy wash at 0.12 sits behind the terminal (its own scrim is
  a light 0.34). Measured: during, only BS_TutorialTerminal and
  BS_TutorialCoach are enabled; after SKIP, the exact list from before. The
  coach card also no longer sits on the header: top-band targets get it
  below, edge-aligned.
- ✅ **It shows once.** `settings.tutorial` in the profile (Save), 0 until
  seen, 1 after finishing OR skipping. Cleared it, rejoined: up at join with
  no input; skipped: the flag read back 1. MenuController hides the menu while
  `BS_Tutorial` is set, so the terminal sits over the office.
- ✅ **Dev panel** (DATA): PLAY THE TUTORIAL (runs it now) and SHOW THE
  TUTORIAL AGAIN (clears the flag).
- ✅ **The last four Parts props are Blender meshes** (batch 11, asset
  87482498645802): CGR_Cigar (band, Neon ember, ash; the client's Tip and
  CGR_Glow kept), CHQ_Cheque (foam board, navy header, gold rules, rosette;
  per-player text still a SurfaceGui on the invisible board, 0.052 in front
  of the deepest detail at 0.045), BRK_BrickPhone (LCD, 15 keys, SEND/END,
  aerial), BBH_StreakBoard (navy cabinet, gold frame, bulbs, a basketball;
  an invisible BBH_StreakFace over its screen for the client). Each falls back
  to its Parts version if the PropLibrary lacks it. New World test checks all
  four. Imported into Broke Street only — the game place waits on her call.
- 🐛 found on the way: the streak board face first came out 5.6 x 0.0 (the
  imported screen's axes are not Blender's); it is now measured in world
  space, and the test asserts the face is the screen's size.

---

## 2026-09-30 (night) — the unused cast at work, her answers, and the shrunken intern

**Full suite after all of it: 122 / 122** (746.6 s, Broke Street, both places
synced). Before any of it: 117 / 118 (622 s); the one failure was real and is
fixed below (the goblin / the interns).

Her answers to the open questions, done:
- ✅ **CASUAL FRIDAY is the poop-stained underwear**, on everybody
  (`Config.PRANKS.CASUAL_KINDS = { "POOP_UNDIES" }`): trousers off, undies on,
  for CASUAL_SECONDS. The old random costumes are still in NpcFactory.
- ✅ **WOLF is bigger.** Shark volatility 1.15 -> 1.40; Wolf 1.30 -> 2.00 and
  bursts 0.034 -> 0.045. MarketSweep, 10 seeds, news simulated, whole-day
  range: Intern 6.3%, Broker 7.5%, Shark 9.2 -> 9.5%, Wolf 10.6 -> **14.8%**.
  Volatility alone barely moved it (the phase drift scales DOWN with Wolf's
  low trendPersistence); the bursts did. Spike / span / run stay healthy.
- ✅ **UI: scale, not offset.** "If it fits it fits": the ~10 labels at 13 px
  stay. Every new or touched GuiObject is sized and placed in Scale from now on.
- ⏳ **Trend phases (the "y = x graphs" question)** — she did not follow the
  question; re-asked in plain words. Nothing changed.

The cast nobody sent, now in scenes (`SetPieces`, "THE CAST NOBODY SENT"):
- ✅ **NPC_Plumber**: the bathroom shuts, he comes up 6 s later, stands at the
  cones looking at the door, and goes back down. "THE PLUMBER HAS LOOKED AT
  IT / He says it is not his department."
- ✅ **NPC_Courier**: THE WIRE's courier crosses the floor on the telegraph
  (measured 33.8 studs from the lift). Caught (the SEC agent is on the floor,
  the same question Fortune's hook asks): stops, faces the agent, hands up,
  walked back to the lift. The caught headline said SHE over a man's rig; it
  is now "THE COURIER WAS STOPPED AT THE LIFT".
- ✅ **NPC_Sunbather x3**: the pool party's guests, out of the lift; one sits
  on the lounger (cushion top measured 1.48, back to the backrest), the others
  stand in the puddles; home when the water drains.
- ✅ **PIZ_PizzaBox**: the first intern of every swarm runs about with a pizza
  on his head (measured 0.04 off his head).
- ✅ **All five hype men**: the party draws its DJ and hype men at random from
  all five, so chains 3 and 4 appear.
- Tests: four new Scenes tests (plumber, wire both ways, pool guests, pizza).

🔴 -> ✅ **The interns were three different sizes.** All three templates read
2.35 in ServerStorage and stood **1.41 / 3.30 / 3.27** on the floor: these
rigs are jointed with AnimationConstraints, which only take their pose in the
Workspace, and NpcFactory measured them mid-build, out of the world. New
`NpcFactory.fitHeight(model, height)` measures in the Workspace (root
anchored, far above the map) and puts the rig back; now 2.350 / 2.350 / 2.350
on the floor. The goblin uses it too (scaled back to his own height with his
soles kept on the floor; he was being scaled into the floor): seated 1.92,
was 3.15. The Cast height test now measures a clone in the Workspace, which
is what found it. Fitting first, then the accessory collision pass (a spell in
the Workspace re-enabled the hair's collision).

---

## 2026-09-30 (late) — batch 10: the sign and the rental, after her reference photos

She sent three pictures: a lit bottle-service marquee held over a club crowd
(the target for the hype men's sign), the batch-9 yellow BUY BUY BUY board
(what it looked like), and a black Maybach GLS (the target for the rental).
`assets/blender/props/batch10.py` rebuilds both under the SAME names and
prefixes, so no game code had to learn new names. Do not rebuild these two
from batch9.py, which is now superseded for them.

- ✅ **HSG_HypeSign is now a nightclub marquee.** A black lightbox in a gold
  frame of Neon bulbs, an amber neon edge round it, a red pinline, a white
  letterboard with rails and BUY / BUY / BUY in black (Arial Narrow Bold,
  letter-spaced), and an arched crest with bulbs, gold stars and a red oval
  badge reading STONK. Both faces are dressed. NpcFactory puts a warm
  PointLight (`HYP_SignGlow`) on the board. Measured on a live NPC_HypeMan:
  3.06 x 4.60, board 0.56 over the head (batch 9: 0.5).
- ✅ **SUV_Rental is now the GLS-Maybach shape, not the GLE.** A blunt upright
  nose, a tall grille of 23 thin VERTICAL chrome slats in a heavy surround,
  slim swept headlights with Neon DRLs and three projectors each, a chrome
  blade under the grille, corner intakes with chrome surrounds and studs,
  chrome round the whole window line, a boxy greenhouse with an upright tail,
  twin-lamp tail with a chrome bar, bonnet creases, ten twin-spoke wheels. No
  badge, no star. Same envelope as batch 9 (7.8 x 6.3 x 18.1), so
  RENTAL_SCALES and the parking search are unchanged. Every wheel piece lives
  in SUV_Tyres / SUV_Rims / SUV_Hubs, which is what keeps them planted while
  the body dances.
- **PropColors learned two finishes** (`assets/propcolors.py`): any palette
  key ending `_glow` becomes Material.Neon (`PropColors.Glowing`), and
  `chrome` / `gloss_black` get Reflectance 0.3 / 0.12 (`PropColors.Shiny`).
  Only batch 10 uses those keys, so nothing older changed.
- Uploaded as **101787786741559**, imported into BOTH places' PropLibrary
  (one copy each, coloured 654 / missed 0, Neon on the four glow parts,
  nothing left in Workspace). Floor place resynced (PropColors, NpcFactory).
- Tests: Cast + Stunts **24/24**, including the sign and the rental dance.
  Both places are still unpublished.

---

## 2026-09-30 (evening) — the owner's playtest notes on the party and the stunts

Her notes, after going through every prank and stunt: pranks all work; the
party's people look "freaky" — the girls on the blocky body "look like dudes";
the BUY BUY BUY sign "looks really bad"; the DJ booth is good; the rental car
is ugly (wanted: the Maybach / the bouncing GLE, without the badge); the jet set
should be bigger and NOT by the desk, and its floating like counter is ugly and
changes size as you zoom; more lasers, and that party treatment on the elite
stunts too. All done, in both places:

- ✅ **The women get a slimmer body.** Bottle girls and sunbathers are built on
  Roblox's own free "Woman" package (bundle 239, verified on the catalog API)
  with its dynamic female head: torso 1.27 wide against the men's 1.94. The
  men keep the normal blocky body. `Config.NPC_LOOK.WOMAN_BODY`, cast `body`.
- ✅ **The BUY BUY BUY placard is a Blender asset** (`HSG_HypeSign`, batch 9):
  yellow board, black frame, raised red BUY BUY BUY front and back (real
  geometry), a green arrow going up. NpcFactory's hype men carry it (parts
  sign kept as the fallback). Measured on a live rig: board 0.5 over the head.
- ✅ **The rental is a full-size, unbranded GLE-style SUV** (`SUV_Rental`,
  batch 9; no badge, no star). Full size cannot come through 4.95-stud lift
  doors, so it is now REVEALED: under a car cover with a gold bow, lasers and
  colour spots on it, a neon wash on every screen, the cover flies off, and it
  DANCES — three hops, then nose/tail and side to side — with its wheels on the
  floor (measured: body up 1.10, tyres 0.000), again every 12 s, then collected
  under the cover. The man from the rental company comes out of the lift.
- ✅ **The jet set is 1.45x and in the open middle of the office**, not by your
  desk. The like count is on a door-sized PHONE beside the set (SurfaceGui,
  PixelsPerStud) instead of a pixel-sized BillboardGui — that kind stays the same
  size on SCREEN, which is why it grew as you zoomed out. Gold lasers, spots and
  a warm wash.
- ✅ **Lasers** (`Stunts:_lightShow`): ten beams round the party from the booth,
  sweeping, plus colour spots; the jet set and the rental get their own palette.
- 🔴 **The chimp band still collided** (a regression run: 2.46 studs; then
  0.16 and 0.03 while fixing it). Routes picked leg by leg at random folded:
  the home leg retraced the way out, so the line walked into itself. The band
  now marches a LOOP — round three waypoints at 120° about the middle of the
  floor, up to eight variants planned, the first with no fold kept (no two
  points ≥10 studs apart along it within 3.2 of each other, the lift mouth
  exempt) — and a follower that cannot keep SPACING waits rather than jumping
  back. Five runs: 5.00, 3.41, 5.00, 5.00, 3.49 (needs ≥ 2.5).
- Assets: batch 9 uploaded as 105741815797641 and imported into BOTH places'
  PropLibrary (Floor place still unpublished).
- **Unused content, for the owner** (audited against code AND the placed map):
  NPC_Plumber, NPC_Courier (the grey coat, WIR_CashTape) and the
  three NPC_Sunbathers are built every boot and spawned by nothing;
  PIZ_PizzaBox is in neither the map nor the code; SGN_BuyBuyBuy and
  CAR_RentedSaloon are now only fallbacks; the POOL costume is unused; only
  three of the five hype men (so three of the five chains) appear.

---

## 2026-09-30 (day) — the five failures, PRANKS, the LARP stunts, and three bugs the tests found

Everything below is in src/ and synced into BOTH places. Final full suite in
Broke Street: **118 passed, 0 failed, 0 skipped / 118** (616 s). The one
standing skip (`Preview/nothing is inside the office bounds`) runs now:
BrokeStreet_Map is a Folder, which has no GetBoundingBox, so
`PreviewRoom.officeBounds` measures its parts. Nothing was published.

### ✅ The five failing tests (HANDOFF_NEXT §3.0) — all real except the lobster
- **Chimp through TraderStation_4's desk.** The chimp is 2.77 x 2.34; turning a
  corner its heading eases while it is already on the new leg, so mid-turn a
  corner of its box reaches 1.81 studs from its centre — and the corridor was
  planned 3.0 wide (half 1.5). `CHIMP_WIDTH` is 3.8 (the turning circle plus
  margin): measured, it costs 2 of 329 floor nodes and none of the 12 reachable
  chaos targets. The wider plan then got the chimp stuck beside the first thing
  it knocked over (no fresh plan fits out of a tight stand-off spot), so it now
  backs out along the leg it came in on, which was cleared at full width. The
  straight-line fallback home (which ignored desks) is now the last resort
  after a second, narrower plan. Measured after: 3 knocks, 390 studs, no desk.
- **Chair thief never sat.** Not the R15 rig: the chair is in his way, so
  `MoveToFinished` only fired on MoveTo's 8-second expiry (stuck 1.76 studs
  short for 7 s, then `Sit` worked first time). He walks with a reach radius
  and a 3 s timeout now. Seated in 0.00 s.
- **🔴 INT_Intern_2 / _3 kept their variant names.** `_spawn` picks one of the
  three intern faces and the clone kept "INT_Intern_3" — so everything that
  finds interns by name (the chair test, Gerald's `soloIntern`, the runner's
  between-test sweep, the collision test) missed two in three of them. This
  is very likely the "Gerald flake". The clone is named INT_Intern; the face
  is on a `Variant` attribute.
- **Chimp band 1.54 studs apart.** Members rode the route SPACING of ARC apart;
  round a sharp bend the straight-line gap is much less. Each chimp now stands
  at the furthest point along the route that is SPACING in a straight line
  from the one in front (never faster than 1.6x the line), and the route no
  longer picks a next stop more than ~100° off its heading. Closest 4.58.
- **Lobster plate underside (test issue).** The cloche's dome is a sphere sunk
  into the plate on purpose; the test measures the Rim and Plate now.
- **Preview spawn over nothing.** One row per name prefix made the layout
  ~3,500 studs deep — past the 2,048-stud Part size limit, so the floor was
  silently clamped. Groups now share rows (each still has its own sign) and the
  floor/trim/walls are laid in ≤1,000-stud tiles. 180 x 203 now.

### ✅ PRANKS — `Services/Pranks.luau`, tests `Dev/Tests/Pranks.luau` (13 tests)
Seven Fortune colour rows (cosmetic, tier 0, once a day, **quiet**: Fortune
telegraphs them and tells its listeners when they land, but draws no land
banner, because only Pranks knows whose name goes on it — `quiet` is a new
row field honoured in `Fortune:_announce`):
CASUAL FRIDAY (everybody in a random HOT_DOG/HORSE/FAT_SUIT/UNICORN_CENTAUR/
GOBLIN for 45 s; "It is <the real weekday>."), THE TAIL (banner to everybody
except the victim; alone: NOTHING IS WRONG WITH YOUR BACK), CLOWN SHOES,
LAUNDRY DAY (poop undies, trousers off), THE GOBLIN ON THE BULL (SetPieces'
bull sitter with a `dress` callback: GOBLIN costume, scaled back to intern
height), and two of ours: **DEMOTED** (shrunk to half height — HeightScale 0.3
leaves the head its own size, the interns' too-big head for free — for 60 s,
then "PROMOTED BACK / There was a mix-up with the paperwork.") and **THE
BALLOON** (a gold foil balloon on a string from your right hand, SORRY FOR
YOUR LOSS, sent to the worst day on the floor if anybody is down).
Not rows: **THE DEBRIEF CHAIN** (yesterday's biggest loser, never solo) and our
**THE BIG HEAD** (yesterday's biggest winner, HeadScale x2.4), decided at the
bell from Round's day trades and put on 4 s after the next opening bell.
**LIQUIDATION FACE** on any liquidation (UGLY_FACE, 1 in 4 MEME_HEAD) until
the next profitable close, with a private toast YOU LOOK HOW THAT FELT.
- Costumes STACK (a player can wear the chain, the shoes and the face at once):
  taking one off the middle restores the ones above it and re-applies them,
  under a per-player lock. Everything comes off at the bell, on a respawn, on
  leaving and at the end of the run. NpcFactory gained SHRUNK and BIG_HEAD
  (scale multipliers) and a `scale` field on costumes.
- The trousers victim is never pranked on top (`setBusyProvider`).
- New client route: a MarketEvent payload with `phase = "toast"` draws one line
  in Alerts' toast strip for one player (used by the face and LOOK INSIDE).
- Dev panel: a PRANKS tab (each prank on you / the room, TAKE IT ALL OFF,
  PRANK STATE). The 15 tabs now exactly fill the rail at 841 tall — a 16th
  would fall below it with no scrollbar (⚪ give the rail a scrollbar first).

### ✅ THE LARP STUNTS + THE PARTY — `Services/Stunts.luau`, `client/Stunts.client.luau`
Seven new `stunt` cosmetics, same gate/ledger/bell as the first four:
THE SCREENSHOT (a phone card on everybody's screen: an improved number, real
one in the small print — measured, nothing under 14 px at 1393x841),
THE JET SET (a plywood private-jet cabin beside your desk — SET 4B on the back
— a photographer intern with a flashing camera, likes climb ~48k then lose
90%), THE RENTAL (CAR_RentedSaloon at 0.7 so it fits the 4.95-stud lift doors,
driven out to a measured clear stretch on the lift's axis, a man from the
rental company, collected after 45 s), THE BOXES (six unbranded bags around
you, LOOK INSIDE answers only the one who looked), THE COURSE (ring light,
CSK_CashStack + a PROP — NOT LEGAL TENDER tent card, two rows of seated
interns), THE FOLLOWERS (six identical interns behind you all day who applaud
when the Bank goes up), THE PARTY (warm lights-down on every client, the disco
ball lowered out of the ceiling and turning, DJ_Booth with a DJ, hype men with
their signs, bottle girls holding BTL_Sparkler with a lit sparkler; 40 s, then
everybody back down the lift). Two wearables in two new WORN slots:
**THE WATCH** (`wrist`, the WCH_TheWatch mesh on the right wrist — "It is on
loan. The shop has your passport.") and **THE ICE** (`neck`, "Iced out. The ice
is acrylic."). Placement everywhere is MEASURED (`Stunts:_clearSpot`).

### 🔴 Found by the new tests (both fixed)
- **Every worn cosmetic was invisible on the body.** Wardrobe glued its
  decorative parts to the Handle with WeldConstraints, which record their
  offset when they activate — on parenting, before the accessory constraint
  moves the handle. SHADES' lenses sat 6.45 studs from the face, SUSPENDERS
  5.68, the WATCH 7.04, ever since Wardrobe was written. Then with Welds UNDER
  THE HANDLE, `AddAccessory` deleted two of five (the lenses). Fixed: a Weld
  with explicit C0, parented to the decorative part. Now 0.30–0.99. The
  wearables test checks every worn item's parts stay on its handle.
- **Patrol officers sat down in traders' chairs.** Walking the aisles they
  brushed a VehicleSeat and sat (Patrol1 in TraderStation_2's chair at 11 s,
  Patrol2 at 20 s) — and a seated officer cannot walk, which is why
  `Heat/an arrest walks the player…` failed in the full run ("COP_Patrol2 did
  not close in: 44.2 -> 44.2"). Officers and every SetPieces visitor have the
  Seated state disabled; the chair thief turns it back on for his one sit. New
  test: `Heat/no officer sits down in a trader's chair`.
- R15 catalog rigs pose through AnimationConstraint attachments: SetPieces'
  `_sitOn` only bent Motor6D hips, so the bull sitter sat straight-legged; it
  handles both now.

### Also
- `tools/resync.luau` compared byte counts only, so an edit that keeps a
  file's length (3.0 -> 3.8) was skipped. It compares content now.
- TestRunner filter takes `A | B | C` (test names contain commas).
- ✅ **The Floor place is synced** (opened in a second Studio window, 25
  scripts updated + 8 created, a final content check showed nothing stale),
  `PropColors.apply(PropLibrary)` re-run there (66 default-grey parts -> 0),
  and a Play boots clean in the GAME role. **It is NOT published or saved** —
  that window is left open for the owner to publish. Closing it without
  publishing throws the sync away (redo: open it, paste tools/resync.luau in
  Edit with syncserve running, then the PropColors line).

---

## Night of 2026-09-29/30 — the owner's review, the cast, the heat ladder

Everything below is merged into src/ and synced into Broke Street (NOT the Floor
place yet). Full suite at the end: **89 passed, 5 failed, 1 skipped / 95** — the
five failures and what each means are in docs/notes/HANDOFF_NEXT.md §3.0.

- ✅ Owner-review fixes: the lobster lunch is a silver cloche (the parts lobster
  read as something else — PG-13); the bathroom shut is a real barrier with
  cones, tape, a readable OUT OF ORDER sign and banners; trousers uses the
  owner's heart boxers via HumanoidDescription; Gerald the goldfish (named,
  bigger, carried out through the lift); the chimp roams and drops banana
  peels; the pool party floods the floor; new colour events (chimp band,
  intern on the bull, sprinkler, low gravity); the pen is a pitchman NPC.
- ✅ Notifications use the real faces (Oswald/RobotoMono/Gotham), a redesigned
  banner and a proper PA; six new PA lines.
- ✅ Heat ladder: patrols at 25/50/75, random arrest risk from 90, a paced
  arrest sequence; NOTICE_MULT 2 below 25.
- ✅ NpcFactory: 21 R15 catalog rigs from the owner's ids (Config.NPC_LOOK);
  costumes for players via NpcFactory.applyCostume. They use AnimationConstraint
  joints, not Motor6D — Interactables' raiseArm now handles both.
- ✅ Batch 8 props modelled in Blender, uploaded with the new Open Cloud key
  (tools/roblox_assets.py, key in .env), inserted and imported (asset
  112712846294676). The money gun uses the mesh.
- ✅ Dev panel: MATCHMAKING self-test, SOLO TELEPORT NOW, PREVIEW room.
- 🔴 Found: `Model:GetBoundingBox()`/`GetPivot()` go stale for a
  PrimaryPart-less model whose parts move by physics (Gerald's welded bowl read
  as never having moved). Measure the parts.
- ⚠️ NOT DONE (two workers hit the usage limit before writing anything): the
  prank events and the LARP flex stunts + nightlife party. Specified in full in
  docs/notes/HANDOFF_NEXT.md §3.1-3.2, handed to the next session.

---

## Two places, a dev panel, and a test suite that found four bugs — 2026-09-29 (evening)

### ✅ 🔴 Matchmaking across the two places
The GAME place is **131847111382039** (same experience, GameId 10768166472, an
identical copy — verified: same ServerStorage counts, same 1,619-part map).
`Config.PLACES.GAME` is set; `Config.STUDIO_ROLE = "AUTO"` makes each place take
its own role in Studio (verified: Broke Street boots `role=MENU (Studio, PlaceId
is Config.PLACES.MENU)`, the Floor place boots `role=GAME`).

What had to change for a real round trip, all in `Party` / `Save` / `Main`:
- **Live GAME servers no longer auto-start.** The 2-second auto-start fired
  before a teleported party landed and made `beginRun` silently discard the
  lobby's difficulty and roster. Studio keeps it (tainted).
- **Launch tickets.** `Party:_reserve` writes `{difficulty, roster}` to
  MemoryStore `BrokeStreetLaunch_v1` under the reserved server's
  PrivateServerId; `_arrival` reads it. TeleportData (client-carried) is only
  the fallback, shape-checked and capped; after `ARRIVAL_WAIT` with neither, the
  day runs for whoever is there. An unreserved live GAME server sends players
  to the menu.
- **Save handoff.** `Save:handoff` saves and releases the lock synchronously
  before every teleport; `reclaim` takes it back if the teleport fails.
- **🔴 `Save:_write` never released a lock.** `rec.lock = release and nil or
  {...}` — `true and nil` is nil and `nil or {...}` is the table, so every
  release wrote a fresh lock. Every join after any server hop waited out three
  retries (~5 s) and then stole the lock; that is the "locked by another
  server; retry 1..3" on every playtest this week. Found testing the handoff:
  after `handoff` the lock was still `studio_…@0s`. Now an explicit `if`.
- The same `x and nil or y` bug was in three shop cards
  (`DeskShop` and two in `Menu`): `state = live and nil or "SOON"` is always
  "SOON". Harmless today (later `set` calls overwrite it, and every Robux id is
  0), fatal the day Robux products exist.
- **TeleportInitFailed** retries transient failures up to `TELEPORT_TRIES` with
  the same options (so a party member still lands in the same reserved
  server); after that the menu runs the day locally ("The lift is stuck").
- **The trip home.** GAME, phase LOBBY after a real ending → `RETURN_HOLD`
  seconds → everyone teleported to the MENU together, behind a BACK TO THE
  LOBBY card (`client/Travel.client.luau`, also the TeleportGui). Verified in
  Studio: card at 30/18 px, `would send 1 player(s) back to the menu`.
- Verified in Studio (MENU): private lobby created in the LIVE MemoryStore,
  ready, START → `mode=local` launch. **Not verifiable in Studio: the teleport
  itself.** The live checklist is at the top of docs/notes/PUBLISH_SECOND_PLACE.md.

### ✅ Dev-tainted runs — probes can no longer write to the owner's profile
`Round:markDevTainted`: a tainted run pays no Cash, writes no history, reaches
no leaderboard (Main's award path skips it and says so). Tainted by: every
Studio run by default (`Config.DEV.STUDIO_RUNS_COUNT = false`), every
BS_Debug method call, every mutating dev-panel action, every test.

### ✅ The dev panel (F2) — `Services/DevPanel.luau`, `client/DevPanel.client.luau`
94 actions in 11 groups (RUN, EVENTS, SCENES, STUNTS, PEN/COFFEE, HEAT, BANK,
MARKET, ENDINGS, DATA, INFO) plus a TESTS tab. Authorised server-side on every
request: Studio, or `Config.DEV.USER_IDS` / group OWNER_GROUP_ID rank ≥ 254 while
`Config.DEV.LIVE`. Verified live in Studio: list, start/bell, argument range
refusal ("HOW MANY must be between 1 and 8."), unknown action, rate limit (31 of
40 rapid calls refused), boat ending on a tainted run (no award). UI: 51 text
objects, min TextSize 16 = 14.95 px at 1393x841, no TextScaled, no grey text.
**Not verifiable in Studio:** live authorisation (Studio lets everyone in) —
needs a non-dev alt account on the published game.

### ✅ The test suite — `server/Dev/TestRunner.luau`, `server/Dev/Tests/*`
66 tests in 10 suites, run from the panel's TESTS tab or
`BS_Debug:Invoke("tests","start",filter)` + `("tests","summary")`. First run
62/65; every failure was real or a real test bug:
- **Entourage rigs were solid** (UpperTorso/LowerTorso `CanCollide=true`): the
  Humanoid re-enables its torso collision regardless of what the script sets.
  Same hole in EVERY SetPieces rig, interns included — "the short people never
  collide with players" was never actually true. New
  `shared/ActorCollision.luau`: BS_Actors never collide with BS_Players (or
  each other) and still stand on the floor. Applied in `SetPieces:_spawn` and
  `Stunts:_rig`; new test `Scenes/no intern can collide with a player`.
- **The lobster landed on the keyboard and phone cord.** Measured: the
  player's edge of a station is full edge to edge (phone, keyboard, mouse pad
  across x -4.4..4.75). `Stunts:_clearPlateSpot` searches the whole desktop,
  nearest the preferred patch first.
- **A bell mid-knock left a prop knocked over forever** (found by reading, by
  the test agent): `_chaosDo`'s nine-frame ease ignored the bell. Chaos token.
- The sunglasses test used `GetPartBoundsInBox` (bounding boxes) and reported an
  overlap that is not there; switched to `GetPartsInPart`. Glasses unchanged.

- The goldfish intern could hit its walk timeout behind a desk and 'eat' the fish
  from 7 studs away; a stuck walk is now snapped on, like every other visitor.

**Final run: 66 passed, 0 failed, 0 skipped in 239.9 s** (Broke Street, Studio).
Profile afterwards: cash $64,797, 7 runs — unchanged by any of it.


### ✅ The dev panel — `Services/DevPanel.luau`, `client/DevPanel.client.luau`
A client door into the dev tooling that works in Studio AND in a live server,
for the people in `Config.DEV` (USER_IDS, or rank >= MIN_RANK in GROUP_ID, and
only while `LIVE = true`; Studio authorises everyone). Authorised on EVERY
request server-side, group rank cached per player (failed lookups retried after
60s). An unauthorised client gets no hello, builds no UI, and a privileged
request from it is refused flatly and logged once. Actions are a fixed
server-side registry with typed arg schemas (enum lists, number ranges) — the
client never names a method, a service, a player or an amount. Rate-limited
per player. Every mutating action taints the run BEFORE and AFTER it runs
(before: NEXT DAY can cash out synchronously; after: START RUN resets the
flag); the three endings refuse outright if the taint did not take.
Console line per action: `[DevPanel] <name> ran <id> -> <message>`.

Groups: RUN (state, start with difficulty, begin trading, freeze/unfreeze/set
the day clock, skip to shop, next day, stop), EVENTS (every FORTUNE_EVENTS,
COLOUR_EVENTS and Config.EVENTS row, built from Config at startup, plus random
blessing/curse, post a headline, ring a phone), SCENES (each SetPieces scene,
interns N/seconds, bathroom shut/open through News' NEWSPAPER surface), STUNTS
(the four via devFire, PA with a line number, tip), PEN/COFFEE (debugTake as
the caller), HEAT (+10/25/50 exact, clear, arrest a ghost, arrest me, bail,
release), BANK (credit/debit 10k/100k, run bank only), MARKET (±5% shock by
asset, close every position), ENDINGS (collapse, FBI boat, cash out), DATA
(devDropRuns, devReset — Studio only), INFO (auth route, PlaceRole, party,
JobId/PlaceId/PrivateServerId, loaded services, what is happening, Save), and a
TESTS tab driving `Server.Dev.TestRunner` (run all / per suite, streamed
results, failures expanded, one run at a time).

Two traps found while building it, both now handled in DevPanel:
- `Round:_settle()` called by hand on a SHORT day schedules no collapse (the
  `task.delay` lives in `Round:tick`), so the run sits in SETTLEMENT forever.
  NEXT DAY schedules the same delayed collapse itself.
- SKIP TO SHOP on the final day would leave Round in SHOP with `_beginPrep`
  refusing and warning every frame. Refused on the final day.

FREEZE does not re-enter TRADING through `_enter`: every phase listener would
hear a second TRADING (Events re-rolls the day, Stunts re-arms everyone).
It writes `timeLeft` and re-broadcasts instead.

Client: DisplayOrder 200 (above menu 90, below loading 10000), one UIScale on a
900-tall canvas, fixed TextSize >= 16 (14.95px at 1393x841), no TextScaled. F2
or the gold DEV chip (48 wide, 6 from the right edge — inside the menu's 56
right margin). Never sinks keys; CLOSE is Modal while open so the mouse is free
in first person.

⚪ Open: STUNTS and PEN/COFFEE are Studio-only because their services are.
⚪ Open: a group-rank change mid-session is not seen until rejoin (cached).

## The probes are tests now — 2026-09-29

### ✅ `Server.Dev.TestRunner` and ten suites
The measurements from "The eight scenes have run" (and the pen, coffee,
bathroom, bail, stunts and endings entries) are automated. `TestRunner`
discovers every ModuleScript under `Server.Dev.Tests`, requires each from a
CLONE (so an edited suite runs without a restart), and runs each test in its
own thread with a timeout (30s, `slow` 90s), then tears down: cleanups LIFO,
`round:stopRun()` (never awards), SetPieces' stage and the stunt folder
cleared, coffee lockouts lifted.

Suites (65 tests): Config 13, World 6, Trade 6, Scenes 11, Bathroom 4,
Bail 3, PenCoffee 6, Stunts 5, Endings 5, Matchmaking 6.

**Safety.** Every run a test touches is DEV-TAINTED: `t.startRun` taints, and
the runner's own Round phase listener re-taints on every phase while a test is
running (registered above Main's award listener, so it runs first). Endings
assert `devTainted == true` on the line before `_collapse`/`_cashOut`, and
compare the player's profile cash / run count / history length before and after
(read-only). Matchmaking forces Party's registry in-memory for each test, so no
synthetic lobby ever reaches the real MemoryStore. The runner refuses to start
over a real, untainted run with players in a live server; Studio is exempt.
Random rolls are held during a test (Fortune's `elapsed` pushed into its quiet
window, the day's market events cleared, the desk phone silenced); the day
clock is frozen at 36000s.

Run: `BS_Debug:Invoke("tests", "start", filter)` then poll
`BS_Debug:Invoke("tests", "summary")`. The dev panel's TESTS tab drives the same
runner.

### 🟠 A bell mid-knock leaves the prop knocked over for good
`SetPieces:_chaosDo`'s nine-frame ease has no token, so a bell inside it is
undone by the ease and `done = false` means no later bell fixes it. Found by
reading; `Scenes/a bell mid-knock still puts the prop back` reproduces it and
fails until the fix in merge/tests.md lands.

### ⚠️ Half of it has only run offline
Verified in lune before Studio ever saw it: the runner itself (72 checks,
mocked game: filters, timeouts, skips, LIFO cleanups, the guard, the taint
backstop); Config against the real Config (13/13); and Trade, Bail, Endings,
Bathroom (paper + accusation + token), Matchmaking and the solo coffee rule
against the REAL Bank/Trade/Round/Heat/Fortune/News/Party wired as Main wires
them (all pass; zero untainted endings, including with Round's Studio
auto-taint switched off). Not run anywhere yet: World, Scenes, Stunts, the
pen/tray tests and the bathroom sign/cone — everything that needs the placed
geometry. Expect the first Studio pass to surface a few test-side mistakes as
well as real ones; the failure details carry the measured numbers either way.

---

## The eight scenes have run, and five features merged — 2026-09-29

One lead session plus five parallel code agents, each owning disjoint files.
Config, Main, Remotes and this file were edited ONLY by the lead, merging the
agents' snippets one at a time, so nothing was written twice at once. The
agents' own entries follow this one.

### ✅ A resync that does not need the Rojo plugin — `tools/`
The plugin still drops on every Play. `tools/syncserve.py` (localhost:8777
only) serves a manifest computed fresh from `src/` plus raw file bytes;
`tools/resync.luau`, pasted into the MCP in **Edit**, updates only the stale
scripts (by byte count), creates missing ones, and puts `HttpEnabled` back.
It is byte-for-byte from disk, so the plugin's own sync is a no-op when it
returns. Add an allow-list at the top when other sessions have half-written
files on disk — that is how five in-progress lanes were kept out of a playtest.
`tools/syntaxcheck.luau` compiles files with lune's `luau.compile` (the real
binary is under `~/.rokit/tool-storage/lune-org/lune/0.10.5/`; the rokit shim
refuses without a manifest). It catches the `(`-after-`)` trap offline.

At the start: the place was stale in exactly two files, as HANDOFF_EVENTS_2
predicted — SetPieces (29,884 vs 43,206) and SetPieceFX (never synced).

### ✅ The eight colour scenes, measured
| scene | result |
|---|---|
| POOL_PARTY | 6 props + sunglasses, all 6 on the floor at y=0 and intersecting nothing; took itself down at 30s |
| BULL_DRESSED | **fixed** — see below |
| CHIMP / CHIMP_BACK | 52 studs at SPEED 26 = 2.0s on screen; tie drift 0.00; stage empty after |
| GOLDFISH | **fixed** — see below |
| CHAIR_THIEF | intern seated in a real `CHR_VehicleSeat` within ~1s, held it |
| WET_FLOOR | **rebuilt** — see below |
| LIGHTS_OUT | ColorCorrection dips to -0.79, holds, rises, destroyed at ~8s |
| TROUSERS | Pants removed, legs repainted, both restored on the bell — **skin fixed** |
| (INTERN_SWARM) | day 1: 6 interns, 9 of 18 disturbed; bell: 0 interns, stage 0, worst displacement **0.000**; day 2: 10 disturbed again |

- **Sunglasses.** The bull faces -Z (body centre at +2.94 in face space). The
  hand-picked `-0.30` put the lenses at z = -1.03: floating 0.7 studs in front
  of the bull. Ray-mapped the face: eyes at x = ±0.50, y ≈ 0.40; head front at
  that height z ≈ -0.08. Offset is now `CFrame.new(0, 0.06, 0.50)`: lens back
  face at -0.16, clear of the head, arms 0.09 past the back of it.
- **Goldfish.** The scene released an ordinary swarm intern and deleted the
  fish on a timer. Measured, the intern was wandering elsewhere when the fish
  vanished — no joke, just a missing fish. It now spawns ONE intern that walks
  to the long side of the desk (from 49 studs), faces the bowl, waits
  `EAT_AFTER`, the fish goes, it leaves. The bowl also floated 0.08 (framed off
  the desk bounding box); it now lands on `DSK_Top`: 3.200 vs 3.200.
- **Wet floor: friction does nothing.** 0.06 friction / 0.2 weight landed on
  every part and the stop from 16 st/s was 0.14 studs wet AND dry — the
  Humanoid controller never reads friction. Replaced with carried inertia in
  `SetPieceFX` (velocity eased at GRIP/s, set on PreSimulation and
  PostSimulation). Stop distance 2.98 studs, speed 6.3 st/s 0.4s after setting
  off; back to 0.14 when it expires. No PlatformStand; steering untouched.
- **Trousers painted everyone the same peach.** Legs are now the player's own
  head colour (BodyColors fallback).

### ✅ Playtest-verified after merging
- **THE BATHROOM**: paper shut, reads OUT OF ORDER / THIS EDITION HAS BEEN
  WITHDRAWN / BACK TOMORROW; `SGN_OutOfOrder` on the wall by the door
  (36.5, 3.60, 12.96) and `CON_Cone` at the door, **still up after the bell**,
  gone when News reopens; accusation named the player at +14s.
  New `SetPieces:setBathroomShut`, wired from `news:onSurfaceChanged`.
- **Bail**: card IN CUSTODY · GHOST · 0:34 LEFT · BAIL · SHARED BANK · $20,000
  · POST BAIL (active), smallest text 17px; posting clears it and toasts
  "GHOST IS OUT. BEACON PAID $20,000 BAIL." (22px).
- **Desk-shop stock**: "Holding 1 · +14 Heat", note bottom = chip top (no
  overlap). TextSize 14, the same role as the rest of the small shop text.
  (Beware: the DeskShop canvas is not the menu's 760 — do not use the menu's
  `841/760` factor on it; I did, and got a false 13.8.)
- **FBI boat**: Heat 70 collapse → `ending=FBI_BOAT heatAtEnd=70`; card and
  viewport render, every line fits its box; per-part projection x -0.34..0.58,
  top 0.79 — only the underwater hull leaves the frame, under an opaque water
  plane. **Leaving do**: `_cashOut` → `LEAVING_DO`, card renders, boat tag
  correctly not rendered.

### ⚠️ NOT yet playtested — the Studio MCP wedged
`start_stop_play` began answering "Start play hasn't finished yet" to both
start and stop, with Studio sitting in Edit. Everything is synced into the
place (54/54 by byte count) but **PEN_PITCH, COFFEE_RUN and the four stunts
have never run**. Their agents' entries below carry exact probes.

### 🟠 Design calls made, reversible
- **COFFEE_RUN needs two players** (`Fortune:_applicable`). Solo it could only
  ever cost you (15s off or 5 Heat) with nobody to be paid.
- **The waiter's tip debits the Bank** (0.4% of quota, voluntary). It is the
  only stunt that touches the Bank; `Config.STUNTS.LOBSTER.TIP_FRACTION = 0`
  and `TIP_MIN = 0` removes it. Andrew's call.
- **The chimp is on screen for two seconds.** Faithful to SPEED = 26; it may
  be too fast to register. `Config.SET_PIECES.CHIMP.SPEED` — a feel call.

### 🔴 The second place (131847111382039) is not a copy yet
Same experience (GameId 10768166472, same group owner) and the same map
(1,619 descendants), but **ServerStorage is empty** — no PropLibrary (58
props), no SetPieces rigs, no COP_Officer, no Props_Drinks — and it has no
scripts. `Config.PLACES.GAME` is deliberately still 0: flipping it arms live
teleporting on the next MENU publish, and a party would land somewhere with
no officer and no props. Make it a full copy (Publish As → overwrite that
place from the Broke Street file), then set GAME to 131847111382039.

### 🧹 My own probe pollution, cleaned
Three test runs reached the real DataStore (a day that ran out while tuning
the wet floor, the boat collapse, the cashout). Each was removed with
`devDropRuns(plr, 1)` after checking the newest entry was the one just made;
the cashout's $5,000 came back out. Profile ends at 7 runs, $64,797, bests
unchanged. **Freeze the day before a long probe**: after `_beginTrading`,
`hook:Invoke("round","_enter",Config.PHASE.TRADING,36000)`.
A second 0-day Broker run from 2026-09-26 (`at` 1790567052) is in the
history and was NOT mine; left alone.

### 🟡 Stale comments, not edited in place
Config's STUNTS `⚠️ DELIVERY IS NOT BUILT` paragraph and the BATHROOM row's
"NOT built here" note; Wardrobe's header on stunts; HANDOFF_SHOP_WARDROBE §3/§5;
HANDOFF_EVENTS_2 §3 (the scenes have now run) and §5.2/§5.4/§5.5.


## The four stunts do something now — 2026-09-29

### ✅ 🟠 CONFETTI_CANNON, ENTOURAGE, LOBSTER_LUNCH and PA_ANNOUNCEMENT were sold and inert
`Services/Stunts.luau` (new), `client/Stunts.client.luau` (new), a `Config.STUNTS`
block appended, two remotes, and Main wiring. SetPieces was **not** touched:
a stunt is something a player does on purpose, with a per-player ledger, and
SetPieces answers Fortune. The three helpers it needed (feet offset, the lift
spot, the default walk) are copied, per "services never require each other".

**The rules.** Once per TRADING phase per player, whenever they like, owned
forever. The server checks the phase, the equipped `stunt` (Save's
`equippedOf`, already ownership-filtered), the day's ledger, and for the PA
the line index — the words are looked up server-side, so a client cannot put
its own text on the floor. Everything lives in `Workspace.BrokeStreet_Stunts`
and the bell clears that folder and bumps `dayToken`, so a waiter still
walking cannot reach into the next day. **No sound anywhere except the
confetti cork** — a PA chime is exactly the sound that gets mistaken for the
ding.

**How each one reads the desc:**
- **Confetti** — four colours (gold, white, red, teal) fired up from just over
  your head for 0.35s, so it comes down on you. The champagne's verified CORK
  for the pop. Emitters are toggled, not `:Emit()`ed, from the server:
  property changes replicate; whether a server-side `Emit` does is not
  something to bet the effect on.
- **The entourage** — three SEC_Agent clones, clipboard and lanyard stripped
  (name match `clip|lanyard|badge|board`) and sunglasses added, so they cannot
  be mistaken for the SEC visit that costs money. They walk **single file
  along the path you walked** — a breadcrumb trail — which is funnier than a
  formation and is the cheap answer to furniture, because your own path
  already goes round the desks. Rigid bodies like the chimp: root anchored
  and written every Heartbeat, limbs on their Motor6Ds so the default walk
  plays, Humanoid state machine off, name and health hidden. Every part
  CanCollide/CanTouch/CanQuery false. Sitting and jumping record nothing (they
  wait in the aisle); a jump over 14 studs (respawn, the cell) restarts the
  trail and they are simply there. Airborne is judged by our own ray, not the
  server's copy of FloorMaterial.
- **The lobster lunch** — out of the lift (doors borrowed silently, only when
  SetPieces has no scene running), across the floor to the chair you are in
  (Wardrobe's binding) or the nearest station, sets a Parts-built lobster on
  `DSK_Top` on the far side from Wardrobe's desk slot, then stands behind your
  chair holding out an empty dish with a **TIP THE WAITER** prompt. Anybody
  may press it; it costs the Bank 0.4% of today's quota (min $250) and is
  attributed to whoever pressed it, and the floor is told who paid for whose
  lunch. Nobody pays and he waits until the bell. The lobster stays on the
  desk until the bell either way.
- **The PA** — a chooser with six lines; the floor gets a bottom-centre banner
  ON BEHALF OF <DISPLAY NAME>. Keyed on `Player.Name`, rendered through
  `Names.upperForUser`, the label carried in the record.

**Compliance, checked not waved through.** The catalogue header says stunt
items touch nothing including the Bank. The tip is a deliberate exception:
debit-only (rule 1), no market effect (rule 3), a voluntary fixed cost not an
advantage (rule 5). `TIP_FRACTION = 0, TIP_MIN = 0` is the strict reading.

**UI.** Chip under the Bank/Heat rail at DisplayOrder 9 (under the terminal at
20); chooser and banner at 21 (over it — a PA the person at their desk cannot
see did not happen). Canvas is Alerts' 900-tall logical canvas; nothing below
TextSize 16 = **14.95px at 1393x841**. No TextScaled anywhere. Label DIM,
value white.

### 🟡 Not yet measured in Studio
Written against code, not the rigs. First things to check: the sunglasses'
offset on the SEC head, whether `dressWaiter` reads as a waiter on however the
SEC suit is actually built (Shirt texture vs part colour vs layered), whether
limbs animate with `EvaluateStateMachine = false` and an anchored root (if
not, they glide as statues, which is the chimp and is acceptable), and a
box-cast of the lobster against the desk dressing.

## 2026-09-29 — SELL ME THIS PEN and THE COFFEE RUN are built

The two cosmetic Fortune rows that pay out (HANDOFF_EVENTS_2 §5.2). Both
stay `kind = "cosmetic"` in Fortune; Interactables acts them out on the
`land` beat because the payout depends on who pressed the prompt. Main
forwards `fortune:onEvent` to `interactables:onFortune` and installs three
one-way handlers (payout -> `bank:credit`, spite -> `heat:add`, away ->
`trade:sendAway`). Interactables still requires no sibling service.

### ✅ The pen
- `PEN_Pen` on every desk that is not currently flipped, resolved fresh per
  event through the ONE resolver (new `fresh` flag skips the world step;
  new `quiet` flag keeps the report to one line per prop).
- Framed off the anchored `DSK_Top`, never the station pivot, and parked in
  `Workspace.BrokeStreet_Interact` — never inside `TraderStation_*`
  (HANDOFF_SHOP_WARDROBE §8).
- Spot is MEASURED: a grid over the desk top, nearest the chair first, and
  the first patch where a box query just above the surface hits nothing
  wins. Wardrobe's desk/shelf spots are skipped by distance because the
  desk cosmetics are CanQuery = false and a query cannot see them. The log
  line says how many pens landed on a measured clear patch.
- Prompt `SELL ME THIS PEN` on **F**, not E: a desk already has three E
  prompts (flip, phone, Your PC) and ProximityPrompts are OnePerButton, so
  on E the pen could lose to whichever was nearer — and pressing E to sell
  it could flip the desk.
- First player: `Config.PEN.CREDIT` (0.06) of today's quota, credited once,
  attributed to them; every pen vanishes; seller sees YOU SOLD THE PEN,
  everyone else sees [NAME] SOLD THE PEN / "You were too slow."
- Nobody in the row's 20s: pens removed, NOBODY SOLD THE PEN.
- Flipping a desk takes its pen with it.

### ✅ The coffee run
- `TRY_CoffeeTray` beside the lift doors (read once from `ELV_Elevator`,
  read-only), floor height raycast, first clear of four offsets that keep
  it out of the visitors' walking lane. Prompt `SOMEBODY HAS TO GO`, 0.6s
  hold — volunteering should be something you meant.
- The volunteer: locked out of trading for `Config.COFFEE.AWAY` (15s) and
  paid nothing. The lock is SERVER-side in two places: `Trade:openPosition`
  refuses first thing, and `orderBlocked` in Main refuses close/closeAll.
  Liquidations are not blocked — a position can blow up while its owner is
  queueing, which is the joke. Nobody is moved; no control is taken.
- **The bonus is paid ONCE, not per head.** The Bank is one shared pool;
  crediting it once per stay-behind would make the payout scale with party
  size (0.15 of quota for four, 0.05 for two), which is the scaling the
  owner ruled out for quota. So the firm gets `COFFEE.BONUS` of quota one
  time and the LEDGER is split: each player who stayed is credited an equal
  slice attributed to them, the slices summing to the bonus to the dollar.
  The run summary says truthfully who was paid for sitting still.
- Solo: nobody else, so nothing is paid. See open question below.
- Nobody inside the row's 30s: the floor takes `COFFEE_SPITE` (5 Heat,
  × difficulty heatMult), unattributed. NOBODY WENT FOR THE COFFEE.

### Teardown
Every phase that is not TRADING runs `_eventTeardown`: pens and tray
destroyed, the runner released (`sendAway(who, 0)`), silently. A second day
builds everything fresh from the next `land`.

### No elevator ding
Nothing here touches the lift doors or ArrestStaging. The tray is placed
beside the doors, read-only.

### ⚠️ Open
- **Solo coffee run is a strict loss** (lose 15s or take 5 Heat). If that
  reads as unfair, the fix is one line in `Fortune:_applicable`:
  `elseif e.id == "COFFEE_RUN" then return #Players:GetPlayers() >= 2`.
  Not done — Fortune is not this lane's file, and it is a design call.
- The runner's terminal does not grey out; it refuses with the reason when
  pressed. Needs a Terminal-lane field (see merge note).
- Pen spot relies on station props being CanQuery = true. If a monitor or
  keyboard mesh is CanQuery = false the pen can land in it; the log line's
  "N on a measured clear patch" count and a box-cast in the probe catch it.

## THE BATHROOM, finished — 2026-09-29

### ✅ 🟡 The bathroom's second beat, and it now costs a news channel
`Config.FORTUNE_EVENTS` BATHROOM had `accuse = 14` and nothing read it.
`Fortune:_land` now schedules `_accuse` `accuse` seconds after landing: a second
banner, `IT WAS <DISPLAYNAME>.`, blurb "The matter is closed.", id
`FORTUNE_BATHROOM_ACCUSED`, same tier as the row. The suspect is a roster member
who is actually in the server; failing that anyone in the server; failing that a
roster name (Studio harness). Keyed on username (`who` in the payload), rendered
with `Names.upperForUser`.

Guarded by `Fortune.dayToken`, bumped at the opening AND the closing bell, so a
beat scheduled late in a day dies at the bell instead of landing in the shop or
on day N+1.

The row also shuts the TOILET NEWSPAPER for the rest of the day (`shuts =
"NEWSPAPER"`, appended in Config). News grew surfaces: `setSurfaceEnabled`,
`isSurfaceEnabled`, `onSurfaceChanged`, for PHONE / TV / NEWSPAPER, all reopened
at PREP and LOBBY. While shut, `recentHeadlines` prints a closed edition (OUT OF
ORDER / THIS EDITION HAS BEEN WITHDRAWN / BACK TOMORROW) rather than a blank page.
Posts still happen and still move the market; you just cannot read them on the
loo. Fortune -> News is a handler wired in Main; neither requires the other.

### 🟡 Open
- The accusation shares the one event banner with market and colour events. A
  colour telegraph landing in the same second overwrites it. Fortune's own
  MIN_GAP (35 s) is longer than telegraph + accuse (18 s), so Fortune never
  collides with itself.
- An event landing in the last ~14 s of the day loses its accusation to the bell.
  That is the guard working, not a bug.
- PHONE and TV share the NewsPost remote, so it is only withheld when BOTH are
  shut. Nothing shuts either yet.
- The wall TV in WallDisplays still shows a canned local headline list and is not
  on the NewsPost feed at all. Found while tracing surfaces; not changed.
- Main's headline provider passes `HEADLINES_SHOWN` (3) and ignores the 9 the
  paper asks for, so pages 2 and 3 of the toilet newspaper are always dashes.
  Pre-existing; not changed.
- The cone and the sign on the door are the lead's (`SetPieces:setBathroomShut`,
  wired via `news:onSurfaceChanged`).

## Bail has a button, and the desk shop shows what the firm is holding — 2026-09-29

### ✅ 🟠 A teammate was in the cell and nobody could pay
`Heat:bail(payerName)` worked, was priced from `Config.BAIL_BASE`, and `Main`
accepted `{ action = "bail" }` on the trade remote. **Nothing in `src/client/`
mentioned bail**, and the client could not have offered it anyway: the price
was in no packet, and who was in the cell reached a client only as arrest
beats, which a player joining mid-sentence never saw.

- **Heat** — `snapshot()` now carries `custody = { { name, secondsLeft } }`
  (sorted by username, the same order `bail` picks its default in) and
  `bailPrice`. The snapshot already went out on every `HeatChanged` and in
  every state push, so the client is right within half a second. `_release`
  now broadcasts too, so the card clears on the release beat instead of up to
  0.5 s later, and the release beat carries `paid`. `bail(payer, target?)`
  takes an optional target and refuses one that is not in the cell ("They are
  not in custody any more.").
- **HUDPanel** — a BAIL card on the left rail under Heat, visible only while
  somebody is inside. IN CUSTODY (red, it is an arrest) · the display name ·
  time left · `BAIL · SHARED BANK` (gold caption, currency named) and the
  price in white · a gold POST BAIL. The person in the cell sees the same card
  with "A teammate has to post it." instead of the button — the server refuses
  self-bail and the card does not offer it. POSTING… while a click is out;
  THE FIRM CANNOT COVER IT when the Bank is short (presentation only;
  `Bank:debit` refuses on its own). A refusal wraps onto the card for 4.5 s.
- **HUD.client** — fires `TradeRequest { action = "bail", target }`, routes a
  `TradeResult` error to the card when it is tagged `action = "bail"` (needs
  the Main change) or arrives while a click is pending, and toasts
  "X IS OUT. Y PAID $N BAIL." in gold on a paid release, because the arrest
  strip says who is back and not who paid.
- **Known gap:** the desk shop covers the HUD for the whole SHOP phase, so an
  arrest triggered by a shady purchase between days shows its bail card only
  once somebody closes the shop (Esc). The jail is 45 s and the shop 75 s.

### ✅ 🟡 The desk shop did not show consumable stock
`inventory[id].uses` had the number and the card's `note` was set once at
build time. `ShopKit`'s `set` takes a fourth argument now — `noteText`, nil
leaves it, "" hides it — and the note label is always built so there is
somewhere to write. DeskShop shows "Holding 3 · +14 Heat" (count in white via
`ShopKit.ink`, the line itself faint), or "Holding 3 · One use each" on a
plain consumable, and puts the original note back when the last use is spent.
The chip keeps the price: a consumable you hold is still for sale, so the
count is not a state and does not go in the action slot.

Two things found on the way, both fixed:
- **The note line was drawn under the price chip on every card, in both
  shops.** Note at y 96-114, chip from y 102 (`CARD_H - PAD - CHIP_H`), and a
  right-aligned note ends exactly at the chip's right edge — 10 of its 14 px
  sat under a chip created after it at 85% opacity. TextBounds cannot see
  occlusion, which is why the 0-overflow audit passed. Description box
  54 → 44 (three lines of 14 is 42; a fourth already overflowed 54), note
  moved to y 84-102.
- **Any `ShopUpdate` without an inventory wiped the client's.** `Shop:
  handleRequest` answers a refusal with `{ kind = "error", message, bank,
  phase }` and DeskShop cleared its inventory before checking for one. Only a
  payload that carries `inventory` replaces it now.

## 2026-09-29 — The endings get renderings: THE FBI BOAT and THE LEAVING DO (card half)

**What.** A run still has exactly two endings and two code paths (`_collapse`, `_cashOut`,
one `survived` flag). It now has four renderings, picked by a new `ending` field that
`Round:_ending` decides once and sends on the terminal PhaseChanged packet and in RunSummary:

| ending | when | card |
|---|---|---|
| `COLLAPSE` | collapse, Heat < `Config.ENDINGS.FBI_BOAT_HEAT` (60) | unchanged |
| `FBI_BOAT` | collapse, Heat >= 60 | THE FBI HAS A BOAT — the collapse card with a ViewportFrame of `BOT_FBIBoat` arriving, lights going |
| `LEAVING_DO` | cash-out | THE LEAVING DO — card half only |
| `CASHOUT` | cash-out with `ENDINGS.LEAVING_DO = false` | unchanged YOU GOT OUT |

**Heat reaches Round through a provider** (`round:setHeatProvider`, wired in Main) — Round
still requires no service. It is read inside `_buildSummary`, before `_enter` wakes the
listeners. Summary gains `ending` + `heatAtEnd`; no existing field changed meaning (Save's
`fromRunSummary` untouched).

**Why 60, not the HUD's 75.** Heat resets to 0 at ARREST_THRESHOLD, so "high at collapse" can
only be 60-99. At 75 the window is so narrow the boat would almost never come.

**The prop.** `BOT_FBIBoat` lives in ServerStorage; `Round.new` copies it to
`ReplicatedStorage.SetPieceModels` (the folder SetPieces already uses for the broadcast set).
The shot is framed off `BOT_Hull` / `BOT_Motors`, not typed-in numbers, so a re-import at a
different size or facing still frames.

**Not built:** the LEAVING DO scene (party on the floor, interns, sunglasses on the bull) — that
is SetPieces; shape described in the merge note. The two FBI rigs on deck from §6.12.

**Measured:** (fill in from the probe — TextBounds of every card line x canvasScale >= 14,
boat NDC extent inside +-1, boat moved > 0 in 0.5s during the approach, light colour changes).

---

## The last two tool cosmetics, and cleaning up after my own probes — 2026-09-28

### ✅ 🟠 `BIG_CHEQUE` and `BRICK_PHONE` had no tool
Both were `kind = "tool"` in `Config.COSMETICS` and `Interactables:_buildTools`
only knew the original three, so both bought, both equipped, and both granted
nothing. `Interactables` reports 14 entries now instead of 12.

**THE OVERSIZED CHEQUE** — 3.60 x 1.50 studs. A player is about 5.8 feet at
5.2 studs, so a foot is ~0.9 studs and the shop's "four feet wide" is 3.6,
which is absurd in a hand, which is the joke. The Handle is an **invisible
grip below the board** rather than the board itself, for the same reason
`bodyFromModel` uses a proxy: the grip maths stays about the hand and not
about the art, so resizing the cheque later does not move it in the hand.

**And it actually updates**, which the shop copy promises. New
`Interactables:_personalise` fills the name and the number on the clone at
grant time (never on the shared template), fed by a new
`setStatsProvider` join in Main. Measured across a respawn:

```
before: PayTo="BEACON"  Amount="$389,000"
  (a better run lands)
after:  PayTo="BEACON"  Amount="$900,000"
```

`bestBank`, not `bestDay` — bestDay counts days survived and bestBank is the
money. They sit next to each other in `profile.stats` and invite exactly that
mistake.

Two details carried over from earlier bugs in this file: the SurfaceGui sets
**`SizingMode`** (left default it ignores `PixelsPerStud` entirely, which is
what made every world screen distorted), and **`TextWrapped` is set before
`TextScaled`** (the other order silently clears TextScaled, and this place's
default TextSize is 8).

**THE BRICK PHONE** — 1.15 studs of handset, ~22% of a player, which is about
a real 1984 car phone against a real person. Neon screen, because "one bar,
anywhere in the building" should be visible. Six parts.

Verified: all five tools in the backpack with correct handles, and all five
survive a respawn.

### ⚠️ A probe wrote two fake runs into a real profile, and there was no way back
Worth recording as a method note, because it will happen again.

Verifying "it updates" needed a better run to exist, so the probe called
`Save:awardRun` twice. That writes to `profile.history`, inflates every best,
adds cash, and **pushes both leaderboards** — in a Studio session whose
DataStore is live. `devReset` (added earlier the same day) clears cosmetics,
cash and codes, which is the right scope for a shop test and no help here.

So `Save:devDropRuns(plr, n)`, Studio-only: drops the N newest history
entries and **recomputes** `runs`, `daysSurvived`, `bestDay`, `bestBank` and
`lifetimeCash` from what survives, rather than subtracting. Hand-patching the
numbers back is how you get a profile that disagrees with itself.

`bestSolo*` / `bestGroup*` cannot be recomputed — history does not record
which mode a run was — so they are only ever **clamped down** to the
recomputed bests. A fake run can never leave a high-water mark; a real one is
never lowered. Both boards are re-pushed, which works because
`_pushLeaderboard` and `_pushModeBoard` use plain `SetAsync`.

Restored, and the result is self-consistent in a way the hand-patch would not
have been:

```
BEFORE  runs=9  bestBank=$900,000  lifetime=$650,797  cash=$84,797
AFTER   runs=7  bestBank=$389,000  lifetime=$64,797   cash=$64,797
```

`lifetimeCash` now equals `cash` exactly, because the seven surviving runs are
where that money came from — which also cleaned up the `addCash` pollution
from the earlier probes that `devReset` had left behind.

**Rule for the next person: a Studio playtest writes to the real DataStore.
Before a probe calls anything that mutates a profile, know which dev method
puts it back.**

### Note: Rojo was still disconnected for all of this
Same as the entry below. Files were pushed byte-for-byte from disk over a
local static server again, `HttpService.HttpEnabled` turned on for it and put
back to `false` afterwards. **The plugin still needs a Connect.**

---

## Cosmetics actually go on now — 2026-09-28

*"wire cosmetics to actually go on the character and fix anything else you
might see."*

Thirty items could be bought, `profile.equipped` persisted correctly by slot,
and **nothing anywhere read it.** New `src/server/Services/Wardrobe.luau`.

### 🔴 FIRST, THE THING THAT MATTERS MOST: Rojo had been disconnected

Before any of this would run, a `Source:find` check came back STALE on every
file. `rojo serve` was alive and healthy on 34890 — the **Studio plugin** side
had dropped, and I cannot click Connect.

A full resync found **28 of 51 files stale in Studio**, and they were not all
mine:

```
Fortune    13,402 -> 20,312     SetPieces  23,359 -> 29,884
Terminal  106,738 -> 109,309    Phone      51,677 -> 53,123
Interact   52,872 -> 54,236     Alerts     42,809 -> 43,932
Party      46,661 -> 47,998     Interactables 91,193 -> 93,558
... 20 more
```

**Every playtest since the plugin dropped was running old code**, for every
lane, not just this one. That is exactly the failure the handoff's big warning
describes, arriving by a route the warning does not mention: not "you started
play too fast", but "the plugin quietly stopped and nothing said so".

Worked around by serving the repo over a local static HTTP server and having
Studio pull each file **byte-for-byte from disk** — so it is a true resync, not
hand-editing, and the plugin's own sync will be a no-op when it reconnects.
`HttpService.HttpEnabled` had to be turned on for that and **was put back to
false** afterwards.

> ⚠️ **ANDREW: click Connect in the Rojo plugin before the next session.**
> Nothing on disk is lost, but Studio will keep booting stale code until you
> do. The `Source:find` check in the handoff catches it in one call:
> ```lua
> return game.ReplicatedStorage.Shared.Config.Source:find("MY_NEW_THING") ~= nil
> ```

Worth considering a startup print of a build stamp so a stale Studio announces
itself instead of being found by accident.

### ✅ Three delivery lanes, because a slot is not a place

`Save:equip` keys `profile.equipped` by `kind`, one per kind. But a slot says
what you *chose*, not where the thing *goes*, and the eight slots land in three
completely different places:

| lane | slots | how |
|---|---|---|
| WORN | `outfit` `accessory` `flair` | an `Accessory` welded to the character, plus BodyColors for a suit |
| DESK | `desk` `shelf` `floor` | a prop at the station **you are sitting at** |
| HELD | `tool` | not this module — `Interactables` already builds and grants tools |

`stunt` still has no delivery and is not handled: those four need a `SetPieces`
scene, which is the events lane's.

**21 templates, all built from Parts** — no cosmetic mesh has ever been
uploaded, same position `Interactables` is in with the money gun. Colours come
from `InteractDefs.COLOR` so the wardrobe matches every other prop in the
building.

A cosmetic with no builder would be sold, marked owned and invisible forever —
the exact bug this service exists to fix — so `_buildTemplates` **warns loudly**
for any it cannot build. It currently warns about nothing.

### ✅ The chair is the desk binding, because there is no other one

There is **no player-to-desk assignment anywhere in this game.** Inventing one
would touch Party, Round and spawning for the sake of a cosmetic.

So the binding is the seat: sit down and your things are there, stand up and
they are gone. It costs one `Occupant` connection per station and it is the
better read anyway — it is your desk while you are at it.

All four stations are geometrically identical, and all three placement spots
were probed clear with `GetPartBoundsInRadius` before anything was written.

### ✅ 🔴 Two placement bugs, both invisible to reading, both found by measuring twice

**1. A rotated part as PrimaryPart makes `PivotTo` destroy the rotation.**
Several props are built on a cylinder, and a cylinder's round axis is X, so the
base part carries a 90° roll. `Model:PivotTo(spot)` sets the PrimaryPart's
CFrame to `spot` outright — throwing that roll away and **laying the fern's pot
on its side**. A visible part's centre is not the model's base either, so the
pot was also buried half-way into the desk.

Fixed with an explicit invisible `Root` at each model's own origin, welded and
anchored. Every builder lays its parts out around (0,0,0) with the base at
y=0, so one `PivotTo` puts the base on the surface, upright, for all 13 props
with no per-prop offsets to maintain.

**2. `TraderStation_*` has no PrimaryPart, so its pivot is bounding-box derived
— and parenting a prop INTO it moves the pivot.**

This was the nastier one. First prop landed at exactly the right spot; every
prop after it was ~1.3 studs off, and re-placing drifted them further each
time. Measured with three props parented in, station 2 reported its own
`DSK_Top` at rel (9.56, 0.12, 7.94) against the (0.79, 0.06, 1.79) that the
three clean stations all agreed on — **an 8-stud error in the station's own
frame.**

And it was not only this service's problem: `Interactables` (DESK_FLIP) and
`SetPieces` both read those same station pivots, so leaving props parented
inside would have quietly moved the ground under two other systems.

Both halves fixed: frame off the **anchored `DSK_Top`** instead of the model
pivot, and park props in their own `Workspace.BS_DeskProps` folder so the
station model is never touched at all.

Measured after the fix, three props on one station:

```
OWN_HUMIDOR  rel(-4.692, 0.125,  2.113)  err 0.0000  up.Y 1.000
SUPERCAR     rel( 6.208,-3.035,  0.013)  err 0.0000  up.Y 1.000
TROPHY       rel( 2.108, 0.125,  0.913)  err 0.0000  up.Y 1.000
station pivot moved by props: 0.0266 studs   (was 8+)
max drift over 1.5s: 0.0000 studs
all four station pivots identical again
```

### ✅ 🟠 The shop could not change what you were wearing

Found by building the thing it feeds. The card had one owned-state, `OWNED`,
and it **locked the card** — so buying a second suit meant you could never wear
the first one again. Thirty items across eight slots and no way to switch.

Four states now, and the two new ones are clickable:

| state | means | colour |
|---|---|---|
| `OWNED` | yours, nothing further to do | green, locked |
| `EQUIP` | yours and not on — click to wear | green, live |
| `EQUIPPED` | on — click to take off | **gold**, live |
| `NOT YET` | a Robux row with no real id | faint, locked |

One button, two verbs: the click buys if you do not own it and equips if you
do. A separate EQUIP control per card was the other option and it is worse —
thirty cards each carrying a control that is dead most of the time, against a
format whose whole point is that the action slot holds exactly one thing.

`Save:equip` already toggles, so unequipping needed no new server path.

### ✅ The joins, and the method that was called in a comment for weeks

- **`Save:ownsCosmetic`** — the method `Interactables.luau:82` has been calling
  in a commented-out hook since the toys were built, and which **did not
  exist**, so the ownership hook could never be wired. It answers `false` for
  an unloaded profile rather than true: handing out items on the optimistic
  read is how a datastore hiccup becomes free cosmetics.
- **`Save:equippedOf`** — returns a copy, so a caller cannot edit the live
  profile by holding the table.
- **`Save:onChanged`** — fires from `sync`, which is already the one place
  every profile edit funnels through on its way to the client. So equipping in
  the shop re-dresses the character with **no extra remote and no polling**.
  Errors are swallowed per-listener: a cosmetic failing to go on must never
  stop the profile reaching the client, or a wardrobe bug reads as "my cash is
  wrong".
- **Ownership is wired but OFF.** `Config.ENFORCE_COSMETIC_OWNERSHIP = false`,
  Andrew's call from 2026-09-27. The whole path is exercised; flipping it is
  one line. What changes on that day is in MONETIZATION_PROPOSAL §4.
- `shop`, `save` and `wardrobe` added to the `BS_Debug` service table. `shop`
  being absent cost a verification round last night.

### Measured, worn lane

```
buy SHADES      -> accessory on character, 6 parts
buy SUIT_NAVY   -> accessory, 6 parts, torso = 0.149,0.196,0.290 = navy exactly
the player's own "Furry Cape" -> untouched (only tagged accessories are cleared)

unequip suit    -> accessory gone, torso restored to 0.0667 (their own skin)
equip unowned   -> refused, nothing changes
re-equip        -> back to navy
shades off      -> suit unaffected
```

### ✅ 🟠 There was no way to reset a profile, and my probes proved why that matters

Verification bought seven cosmetics, burned two codes and injected $360,000
into a **real, persisting** account. `Save:addCash` refuses negatives and
nothing else could undo any of it.

So `Save:devReset(plr, cash)` — Studio-only, guarded on
`RunService:IsStudio()` rather than a flag because a flag can ship true by
accident and this wipes purchases. No remote, no client path.

Used it to put the owner back: **$64,797, zero cosmetics, all codes
redeemable again** — exactly where it stood before today. Verified the undress
propagated all the way through: only her own cape left, torso restored, no
props in the world, all four station pivots identical.

### 🟠 Still open

- **Stunts still do nothing.** Four items sell a `SetPieces` scene that does
  not exist. Events lane owns it. The card will read EQUIPPED, which is true —
  it is equipped, it just has no delivery.
- **Suits are BodyColors plus a lapel piece, not a real Shirt/Pants.** Roblox
  cannot dress a character without uploaded clothing assets. It reads correctly
  at floor distance; a real shirt/pants pair is two asset ids and the accessory
  can stay.
- **`shelf` is on the desk's back-left corner, not a shelf.** "Behind you" in
  the shop copy is aspirational — there is no shelf in the station, and
  inventing wall geometry is a Studio job, not a runtime one.
- **Two tool cosmetics have no tool.** `BIG_CHEQUE` and `BRICK_PHONE` are
  `kind = "tool"`, and `Interactables:_buildTools` only knows the original
  three. They buy, equip and grant nothing.
- **The nameplate floats above the head.** It says the right name via
  `Names.of`, front and back, but a desk plate would be better once a desk
  binding exists.

---

## Both shops, and the one that was never built — 2026-09-27 (overnight)

Andrew, going to bed: *"let's like upgrade the shop a little bit to be a
better format... we have a bunch of not enough friction going on right now. Add
some more friction to my life. I mean, that doesn't mean mess up. I mean, just
like add more stuff... it's Wolf of Wall Street after all. Like, try to figure
some fun stuff to add. Like, some LARPing stuff."* Complete creative freedom,
back in the morning.

### 🔴 THE FINDING: there are two shops and one of them had no client at all

She said *"we have two shops. We have a shop outside of the lobby and we have a
shop before the lobby. Uh, or wait, that's the same thing"* — and she was right
to correct herself. `Menu:_buildShop` is one screen reached from two entry
points (the title rail, and from inside a lobby). That is not two shops.

**The actual second shop is the between-days one, and it did not exist.**

- `Config.PHASE_DURATION.SHOP = 75`. Every day, after the debrief, the run
  enters a 75-second SHOP phase.
- `Alerts.luau:948` throws up a card reading **THE SHOP IS OPEN**, with the
  line *"Shop money and quota money are the same money."*
- `Shop.luau` is 420 lines and completely functional: twelve items, debits
  Bank, charges Heat, refuses overdrafts, broadcasts every purchase to the
  whole party, answers `ShopRequest` / `ShopPurchase`.
- **A grep of `src/client/` for those three remotes returned nothing.**

So: 75 seconds a day, of a fully built service, announced by name, with no way
in. Now `src/client/UI/DeskShop.luau`, wired in `HUD.client`.

### ✅ The catalogue — 22 new items, and slots are the friction

`Config.COSMETICS` went from 8 to 30, appended at the end of `Config.luau` per
the rule at the top of that file.

The mechanism for "more friction" was already sitting in `Save:equip`, unused:
it keys `profile.equipped` **by the item's `kind`**, one item per kind, and
toggles. So `kind` is a SLOT. Four new ones — `desk`, `shelf`, `floor`,
`stunt` — beside the existing `tool` / `outfit` / `accessory` / `flair`, which
means a fully kitted player is flexing eight things at once and had to choose
within every single one. It also gives the 99 R$ `EXTRA LOADOUT SLOTS` pass
something concrete to sell, which it did not have before.

| slot | label in the shop | items |
|---|---|---|
| `tool` | IN YOUR HAND | 5 |
| `outfit` | THE SUIT | 2 |
| `accessory` | WORN | 4 |
| `flair` | THE NAMEPLATE | 2 |
| `desk` | ON YOUR DESK | 6 |
| `shelf` | BEHIND YOU | 4 |
| `floor` | BESIDE THE DESK | 3 |
| `stunt` | ONCE A DAY | 4 |

The things she asked for by name are in: Rolexes (`WATCH_TRAY` — a velvet tray
of six, *"you are wearing a seventh"*), cigars and bottles (already there, plus
`OWN_HUMIDOR` and `OWN_ICE_BUCKET` for your own shelf), buyable events (the
`stunt` slot), and **the tiny car** — `SUPERCAR`, 45,000: *"Arrives in a
display case beside your desk. It is four studs long. You may sit on it."*

The cheapest item in the game is now `FERN` at 1,000: *"It is not doing well.
Nobody has claimed it."* An economy needs a thing you can afford on day one,
and the most fun thing to own is the cheapest possible thing.

**Dancers became `ENTOURAGE`** — three men in suits who follow you for the rest
of the day and *"do not speak and will not explain themselves."* PG-13 is
non-negotiable and an entourage of hangers-on is funnier than the literal read
anyway.

**⚠️ STUNT DELIVERY IS NOT BUILT.** The four `stunt` rows are catalogue data
and both shops sell them, but the thing that makes confetti appear is a
`SetPieces` scene and `SetPieces` belongs to the events lane
(`docs/notes/HANDOFF_EVENTS.md`). Written down, not written.

### ✅ `UI/ShopKit.luau` — one card format, both shops

New module, and both shops draw from it, because two card designs in one game
is how a build starts looking assembled rather than made.

The format comes from `reference/shop_format/` — three screenshots of her own
earlier game, saved with `SHOP_FORMAT.md` listing what to take and what not to.
Taken: title top-left and oversized, art left, description **right-aligned**,
action bottom-right, so thirty cards scan as fast as two; **the state lives in
the action slot** (`OWNED` replaces the price chip at the same size in the same
place, nothing moves); bundles show contents as tiles; banded section headers;
the codes panel. Not taken: the stud texture, the tildes, the cartoon outlines,
rainbow category colour.

**Price chips always name their currency.** This game has three (Bank, Cash,
Robux) and two of them are dollars, so a bare number in a chip is genuinely
ambiguous — the whole two-currency split in DESIGN.md §3 depends on the player
never confusing the firm's money with their own. Eyebrow FAINT, value INK:
grey the label, never the value.

### ✅ Halftone and the "dashing lines", and what they cost

Both asked for specifically: *"the dashing lines look pretty good, I can't
lie."* Roblox UI has no procedural fill and uploading a tile needs her, so both
are built from Frames — which means both have a price, and the first version
did not pay attention to it.

**Measured: the texture layer was 690 of the shop page's 1,689 instances — 41%.**
Decoration does not get to charge that. Three changes:

- dots lost their `UICorner` (a 4px square at 8% opacity is indistinguishable
  from a circle, and rounding every dot doubled the cost)
- the halftone grid went 12x3 → 9x2
- the per-card hatch went 3 strokes → 2

| | before | after |
|---|---|---|
| SHOP page instances | 1,689 | **1,314** |
| texture | 690 (41%) | **315 (24%)** |
| placeholder art | — | 577 (44%) |

The remaining 44% is the placeholder icons, and that is temporary by
construction: each real icon replaces ~14 Frames with one `ImageLabel`, taking
the page to roughly 780. `docs/notes/ICON_BRIEF.md` has all 38, with a paste-ready
image-generation prompt each.

Also in: `ShopKit.sweep`, the slow gradient she noticed on the reference
headers and flagged herself as *"maybe not"*. She is right at that speed. At a
**20-second** cycle in navy → deep-gold it stops reading as a toy, because the
eye never catches it moving. `GRADIENT_PERIOD` and the two stops are the only
knobs, and `ShopKit.TEXTURE = false` removes every texture in one edit.

### ✅ 🟠 THE 14px FLOOR — two facts nobody had written down

This is the rule six separate bugs in this project have broken, and measuring
it properly turned up the reason it is so easy to get wrong.

1. **`TextBounds.Y == TextSize` exactly**, on all four faces this game uses
   (Oswald Bold/Medium, RobotoMono Bold, Gotham). Verified 13 through 18.
2. **`TextBounds.Y` INCLUDES the canvas `UIScale`.** Measured directly: the
   same TextSize-13 label reports 13.00 at scale 1.0, **12.00** at 0.947, and
   **14.00** at 1.1066.

Which explains the whole thing. Her reference window is 1393x841, the menu
canvas is 760 logical, so her scale is 841/760 = 1.1066 — and a `TextSize = 13`
label measures **exactly 14.00px** at her window. That is how
`Menu.TYPE.MICRO = 13` was calibrated, and it passes with nothing to spare.

It also means **a measurement taken in this headless Studio is not comparable
to hers without converting**: this window is 800x600, scale 0.947, so the
factor is 1.1066 / 0.947 = **1.1681**. My first audit multiplied by 841/760
instead and understated every number on the page.

The first version of ShopKit used 13 for five roles and measured **141 of the
shop's 268 labels sitting on 14.02px** — passing, but every piece of small type
on the page at the exact minimum, one window resize from failing and timid
besides. Every small role is 14 now.

| | menu shop | desk shop |
|---|---|---|
| visible text objects | 268 | 96 |
| minimum at 1393x841 | **15.18px** | **14.75px** |
| under 14px | **0** | **0** |
| overflowing its box | **0** | **0** |

**Note for the next audit:** only ONE menu screen is visible at a time, and an
audit that walks `PlayerGui` for visible labels therefore measures one screen.
The "BrokeStreetMenu 135 labels, min 14.0px" figure in the entry further down
this file was the TITLE screen. The SHOP screen had never been measured.

### ✅ CODES — a feature we did not have, end to end

Reference `03` has a codes panel and this game had nothing. `Config.CODES`,
`Save:redeemCode`, a `profile.redeemed` set, and the panel in both the UI kit
and the menu shop.

Cash only (DESIGN.md §10a rule 3), and **never a random reward** (rule 4) — a
code is exactly where that rule would get broken first. Codes are public the
moment one person has them, so nothing is worth more than a couple of surviving
days.

Verified through the real remote, one call at a time:

```
redeem 'fern' (lowercase)  ok=true   $1,000. Exactly enough for the fern.
redeem 'FERN' again        ok=false  You have already used that one
redeem 'stonk street'      ok=true   $5,000. Thanks for turning up.
redeem 'NOPE'              ok=false  No such code
cash 64,797 -> 70,797                (+6,000 exactly)
```

Case- and space-insensitive via `Config.normaliseCode`, because nobody types a
code the way it was written down. **"No such code" and "already used" are
deliberately different replies** — one "that did not work" is the most annoying
possible answer, because the player cannot tell whether to keep trying.

#### ⚠️ One line that would have broken the whole feature silently
`Save:_write` builds an explicit payload rather than serialising the profile, so
a new field is invisible to it. Without `redeemed = profile.redeemed` in that
table every code in the game is redeemable again on the next join, and nothing
anywhere would have complained. Caught by reading `_write` before trusting it;
there is a comment on the line now.

Retired codes are also **not** dropped by the sanitiser, unlike cosmetics: a
retired code must stay redeemed or bringing the same string back for a later
event pays everyone who claimed it the first time all over again.

### ✅ 🟠 Six shop items were being sold for the party's shared money and did nothing

`Config.SHOP_ITEMS` has twelve rows. Verified by grep which ones have a
consumer:

| live | dead |
|---|---|
| `INSIDER_TIP` `Shop:_useInsiderTip` | `EXTRA_SLOT` |
| `PUMP_KIT` `SPOOF_BOT` `BOILER_ROOM` via `EFFECTS` | `FAST_EXEC` |
| `BRIBE` heatRelief in `purchase` | `INDICATORS` |
| `OFFSHORE` `Heat.luau:244` | `SECOND_MONITOR` `COFFEE` `BIG_STEPS` |

All six shady items work. **Every clean item is a no-op.** That was already in
this file as a 🟡, but it stops being cosmetic the moment a shop exists to sell
them: the desk shop spends the SHARED Bank, the same pool the quota is measured
against, so a 22,000 no-op takes the party's money for nothing.

`Config.SHOP_ITEM_LIVE` now lists them, the desk shop shows them **locked with
the reason on the card**, and — because a client-side lock is not a safety
property — `Shop:purchase` refuses them too. Shown rather than hidden because
the clean column existing is the design (DESIGN.md §7) and hiding them is how
they get forgotten. Unknown ids default to LIVE so a new item works the moment
it is added.

```
INSIDER_TIP  ok=true   the owner bought Insider Tip for $18000.
EXTRA_SLOT   ok=false  Extra Position Slot is not stocked yet.
BRIBE        ok=false  insufficient funds: need 52000, have 32000
```

Disposition for each of the six is in `docs/notes/MONETIZATION_PROPOSAL.md` §3.1 —
it recommends **cutting** `FAST_EXEC` (it sells the removal of a confirm delay
that does not exist) and `BIG_STEPS` (it has to take working stake steps away
first), and wiring the other four. Not acted on: that is her call.

### ✅ Two bugs of my own, both caught by driving the real path

- **`ShopPurchase` takes `req.item`, not `req.id`.** My first wiring sent
  `{ id = itemId }`, which makes `Shop:handlePurchase` read `""` and answer a
  bare `"Rejected."` — a message that looks like a permissions problem rather
  than a typo.
- **`ShopUpdate.heat` is the Heat SOURCE KEY, not an amount.**
  `Shop:_broadcast` forwards `item.heat` verbatim and that field indexes
  `Config.HEAT_SOURCES`, so it is a string like `"INSIDER_TIP"`. `tonumber` on
  it is nil, and the purchase log silently dropped the Heat off every line: the
  purchase appeared, the cost that gets the party arrested did not. Resolved
  through `HEAT_SOURCES` now, same as the card does it.

Neither was visible in the code. Both showed up the first time a real purchase
went through a real remote:
`the owner bought Insider Tip — $18,000  (+14 Heat)`.

### ✅ `Menu.get()`, and why the OWNED state looked broken when it was not

Added, mirroring `Phone.get()` and `Terminal.get()`.

`_paintShop` is gated on `self.screen == "SHOP"`, so forcing a screen's
`Visible` from a probe shows the page and never repaints it — and FERN and
ENTOURAGE read as still-buyable after being bought. Nothing was wrong. Driving
`show("SHOP")` through the accessor gave the real answer:

```
FERN        locked=true   OWNED
ENTOURAGE   locked=true   OWNED
SUPERCAR    locked=true   CASH / $45,000    <- cannot afford; price stays WHITE
PASS_CHANT  locked=true   NOT YET / 149
```

And the reason a probe needs the accessor at all: **the MCP executor's
`require()` returns a fresh module table**, so `Menu.get()` is nil there. An
injected LocalScript requiring the real instance shares the game's cache. That
is already documented further down this file; it cost two calls to rediscover.

### ✅ The Robux tier — built, rendered, and completely inert

`Config.ROBUX`: five passes, one bundle, two dev products. **Every id is 0**,
the same pattern as `Config.PLACES.GAME`, so the code is finished and nothing
can be purchased until she creates the products and the ids land.

Rendered anyway, locked, with the chip reading `NOT YET`. Hiding the section
until the products exist would mean nobody ever sees the page the way it will
ship — including her — and the first time it appeared it would be untested.

Her decisions, honoured: **no cash boost** (*"that kind of ruins the point of
the game. So I, that's why I originally said no"* — and the proposal's §1.3
agrees for a second reason), **no admin abuse** (*"that's kind of corny"*),
wardrobe in, emotes in, snack machine in.

A startup `assert` now enforces that every Robux row states what it gives
before purchase, because a "mystery" button is a paid random item and that is
the highest-risk category there is. `PASS_WARDROBE` was also checked against
the Cash catalogue and correctly refused as `"No such item"` — the two tiers
genuinely do not overlap, which is the invariant in the proposal §2.1.

### The desk shop's four differences from the menu shop, all deliberate

Same cards, opposite room:

1. **It spends the SHARED Bank**, so the Bank is the biggest number on screen
   and it is labelled SHARED.
2. **There is a clock.** 75 seconds, shown, red under 15. Nobody browses here.
3. **Purchases are party-visible** — `Shop` broadcasts who bought what to
   everyone on purpose, so the panel carries a live log of it. Four players
   spending one balance without seeing each other do it is how a co-op game
   turns into an argument.
4. **Heat is on the card next to the price**, in the warn colour, because it IS
   part of the price.

SHADY runs first. It is the half that trades Heat for edge and the reason the
shop is a decision rather than a vending machine — and leading with six locked
clean cards would make the room look broken.

Verified live: opens on the SHOP phase, closes on every other phase including
the terminal ones (a collapsed run must not sit under a shop panel), Bank
updates 50,000 → 32,000 on a purchase, consumables stay buyable because
`Shop:purchase` adds uses rather than refusing.

### 🟠 Still open, from this lane

- **Stunt delivery.** Four items sell a `SetPieces` scene that does not exist.
  Events lane owns it — coordinate.
- **Nothing is worn or placed.** 22 of the 30 cosmetics are desk/shelf/floor
  props and nothing reads `profile.equipped` — `Save:ownsCosmetic` still does
  not exist either (`Interactables.luau:82` calls a method nobody wrote). The
  shop now sells a lot more invisible things than it used to, which makes
  `docs/notes/MONETIZATION_PROPOSAL.md` §3.2 the next job rather than a nice-to-have.
- **The desk shop does not show consumable stock.** `inventory[id].uses` has
  the number; the card's `note` is set once at build time and has nowhere to
  put it. Wants a note override on `ShopKit`'s `set`. Worth doing before
  anybody plays a second day holding three insider tips with no way to see it.
- **38 placeholder icons.** `docs/notes/ICON_BRIEF.md`. Not blocking — the
  placeholders are a designed glyph system, not grey boxes — but they are 44%
  of the page's instances.
- **No narrow/mobile variant of ShopKit's type ramp.** Menu drops MICRO to 12
  on a narrow window; ShopKit has one column of sizes. The canvas is calibrated
  for an 841-tall window and a much shorter one puts the whole menu under 14px,
  which is pre-existing and not specific to the shop.

---

## The menu bleed-through was already fixed — the race was not — 2026-09-27

### ✅ 🔴 The in-game HUD drawing under the menu
The entry further down this file (*"The whole in-game HUD keeps drawing
underneath the menu"*) is **stale**. `Menu:_setWorldUIVisible` was added after
it was written: `Menu:setVisible` disables `BrokeStreetHUD` and
`BrokeStreetOverlay` and switches off `ProximityPromptService`, which is what
was taking `RUB THE BULL` off the top of the menu.

Worth recording how the stale entry nearly cost a duplicate fix: a grep for
callers of `HUDPanel:setVisible` returns nothing, and `MenuController` never
mentions the HUD, so both of the obvious checks agree with the stale entry.
The fix is one level up — at the **ScreenGui**, not the panel — and in the
file that owns the modal rather than the one that owns the transition.
**Grep for the effect, not for the API you expected somebody to use.**

### ✅ 🟠 …but a load-order race could still let it through
Real, and it would have presented as the same bug intermittently.

`HUD.client`, `TradingTerminal.client` and `MenuController` are separate
LocalScripts and **none of them has a PlaceRole guard** — only MenuController
does, and it guards the other way. So all three run in the MENU place and the
order they finish their `WaitForChild` chains in is undefined.
`_setWorldUIVisible(false)` walks `PlayerGui` **once**, so a `BrokeStreetHUD`
that parents itself in a moment later comes up at its default `Enabled = true`,
on top of a menu that already believes it hid the world.

Fixed by making the suppression **sticky** rather than a one-shot sweep:
`self.worldUIOn` remembers the state and `Menu:mount` connects
`parent.ChildAdded`, so a late arrival is switched off on the way in. The set
of names moved to a module-level `WORLD_GUIS` so the hook and the sweep cannot
drift apart. Disconnected in `destroy`.

**`TradingTerminal` is deliberately NOT in the set**, and this is the part that
would have been a regression rather than a fix. It is the one client root that
starts `Enabled = false` and is opened by a ProximityPrompt, so it can never be
showing while the menu is up — and putting it in the set would make the
*restore* pass switch it **on** when the menu closes, popping the trading
overlay over a player who just pressed START.

### Measured, both directions, in a live playtest
Not read — probed in the `Client` datamodel.

| | menu up | after LaunchRun{mode="local"} |
|---|---|---|
| `BrokeStreetMenu` | Enabled=true | false |
| `BrokeStreetHUD` | **false** | **true** |
| `BrokeStreetOverlay` | **false** | **true** |
| `TradingTerminal` | false | **false** ✔ stays shut |
| `ProximityPromptService` | **false** | **true** |

The race itself was exercised, not argued about: a `ScreenGui` named
`BrokeStreetHUD` parented into `PlayerGui` with `Enabled = true` **while the
menu was up** read back `Enabled = false` 0.5s later, and an unrelated
`ScreenGui` in the same test was left at `true`.

The close path was driven through the real remote —
`LaunchRun:FireClient(plr, { mode = "local" })` — rather than by calling the
method, so what is measured above is the path a player actually takes.

---

## Lane C — what is left, what is unproven, what went wrong — 2026-09-27

The state of the readout lane at the end of the session. Everything below is
either **not done**, **done but never seen by a person**, or **a mistake made
along the way that is worth not repeating**. The fixes themselves are written up
under the dated headings below this one.

---

### 🟠 NEVER SEEN BY A HUMAN — measured only
`RenderStepped` does not fire when Studio is driven through the MCP, so nothing
in this list has been looked at. Every number is real; none of the *feel* is.

- **Drag-to-spin feel.** `DRAG_GAIN` 0.010 rad/s per pixel and the 8 rad/s cap
  were tuned on arithmetic, not on a hand. Sit in a chair and flick it: does it
  want to be heavier or lighter? Is **left mouse** even the right button? It is
  sunk above the camera's binding while seated, so right-drag still orbits — but
  that is a guess at what feels natural, not a tested one.
- **Chair input latency.** The drive loop is server-side and the mouse shove is
  a `ChairSpin` remote, so both carry about one round trip. Every test used a
  dummy seated BY the server, where the server also owned the physics — the real
  ownership path (client owns the assembly, constraint properties replicate
  down) has never been felt. If it is sluggish, move the drive loop into a
  LocalScript for the occupant; that is a contained change.
- **Chair speed and turn rate.** `MAX_SPEED` 18 studs/s (walking is 16) and
  `TURN_RATE` 3.0 rad/s. Numbers, not judgement.
- **The camera pull-in.** The clamp maths is verified at six positions, but the
  *motion* — sliding along the glass, whether `MARGIN` 0.6 is enough to stop the
  near plane clipping through in a corner — is unseen.
- **The desk monitors at PPS 150.** Correct aspect and 1.11x oversampled at desk
  range on paper. Nobody has sat at one.
- **The event banner at 124 tall.** Overflow is measured at 0.0px for three
  blurb lengths through the real slam path, but the last screenshot Andrew
  sent was of the broken version.

### 🟡 OPEN WORK
- **`uiColor` on `Config.ASSETS`.** Ticker symbols are all amber now because the
  per-asset colours are world-prop colours and three of them (STONK, BNN, DOGZ)
  collide with the green/red that means up and down. Per-asset colour on the
  ticker wants a second colour field chosen for type. **Blocked: `Config` belongs
  to the other lane** and may only be appended to.
- **The quota board is the weakest surface.** Its header and regime line sit at
  8-9 screen px and the quota/bank values at 11, against the ticker's 36. It
  allots small fractions of its height to five stacked rows, so this is a layout
  pass on that board, not a sizing one.
- **The TV crawl.** Went 6.7 -> 16.3 screen px when `SizingMode` was fixed, which
  is readable, but it is still the smallest thing on any board and it shrinks
  further the more headlines are concatenated into it.
- **`_buildCard` still writes `660 x 292` as a literal.** The event banner's size
  was written in two places, they drifted, and that was the notification bug. The
  banner is now three constants; the phase card is not. If that card ever
  misbehaves, look for a second copy of the number before looking at the labels.
- **`Phone`'s avatar initial** takes the first letter of the username. Its
  "callers" are mostly not players (Vinnie, the desk, the SEC), so it needs its
  own think rather than a blanket swap to display names.
- **Chairs driven somewhere silly.** Untested: shoving a chair through a desk
  with a player in it, driving one into the jail, and driving one off the floor.
  The resting spot is now clamped into the floor rectangle so it cannot be
  frozen outside or fall past `FallenPartsDestroyHeight` (-500), but the
  in-flight cases are unexercised.
- **Asset permission errors in the console**, repeating on every boot for three
  ids: `121056031164064`, `134086212232496`, `114298320282654`. These arrived
  with the other lane's event-props batch, not from here. Flagged because they
  are now permanent noise in the boot log.

### ✅ CLOSED BY DECISION
- **Leaderboard display names.** Andrew, 2026-09-27: *"the leaderboard is
  fine."* It resolves offline users through `Players:GetNameFromUserIdAsync`,
  which returns usernames and has no display-name equivalent without a
  `UserService:GetUserInfosByUserIdsAsync` call plus cache changes in `Save`.
  Not doing it.

---

### ⚠️ MISTAKES MADE THIS SESSION
Recorded because each one cost real time and each is repeatable.

1. **Wrote a wrong explanation into the log and into memory, and it hid the
   real bug for two rounds.** Every world SurfaceGui reported a flat 800x600
   `AbsoluteSize`; I concluded it was a headless-Studio artefact and built a
   workaround. It was the actual `CanvasSize`, because `SizingMode` was
   `FixedSize`. **When a measurement disagrees with the model, check the
   property that would explain it before blaming the tool.** One read of
   `SizingMode` at the start would have saved the whole detour.
2. **Solved a symptom of that bug and had to undo it.** The proportional-stroke
   "fatten" pass was written while the type was squashed 7.2x, so it looked
   hairline and a scaled stroke seemed right. Once the distortion was fixed the
   same rule put a 6px stroke on a 96px glyph and turned the board into a green
   blob. ~120 lines of glyph-solving machinery were added and then deleted.
3. **Tested chair physics from the menu state for an hour.**
   `MenuController.freezeCharacter` anchors the HumanoidRootPart; sitting welds
   the character in, so the anchored root makes the whole assembly immovable
   (`AssemblyMass` reads `inf`). Start a run first.
4. **Poked a constraint that a Heartbeat loop rewrites every frame** and
   reported the result. The write was erased before it did anything; the reading
   was meaningless. Drive a rig through its real inputs.
5. **Left a test dummy seated in a chair**, then concluded from the wreckage
   that `Humanoid.SeatPart` reads nil on the server — and wrote that as a code
   comment. It does not; the dummy was simply occupying the seat so the real
   player never sat. Comment corrected. Clean up test fixtures in the same call
   that creates them.
6. **Destroyed a chair** by driving it somewhere it fell past the kill plane.
   Playtest-only, but it is why the resting spot is clamped now.
7. **A patch script re-read a file from disk and silently discarded a `require`
   line it had already inserted**, leaving `Names` referenced but never required
   in `Alerts.luau` — every arrest and debrief card would have errored. Caught
   by grepping the requires after applying rather than trusting the script's
   success message. **Verify the edit, not the exit code.**
8. **Compared raw writes/sec across sessions and drew a conclusion from it.**
   The metric counts *changed* properties, so it tracks how much the market
   happened to be moving, not the code — same build, two sessions, 1784/sec and
   3761/sec. Use **writes per changed string**; it is stable to about +/-2%.

---

## Wiring the slate, part 1 — 2026-09-28

Andrew: *"yes wire them all, start with the short people fix and also do the
assets that we need."* This is the first pass. **Nothing in it is verified** —
see the Rojo note at the end.

### ✅ THE SHORT PEOPLE — the chaos half, finally
They were built in the interns pass and have been in the game ever since. The
reason the floor still read as having none on it:

- **`CanCollide = false` on every part.** The comment said it outright: *"they
  get underfoot visually, never physically."*
- **`_roamPoint()` picked a random spot in a box every 1.6 seconds.** They were
  not going anywhere.

**Ghosts that jog.** Everything actually asked for — flipping things, causing
trouble — was the half left out.

Now they pick a **prop**, walk to it, and knock it over. `_chaosTargets` finds
everything they may disturb once and remembers where it started;
`_chaosDo` tips or sweeps it; `_chaosRestore` puts the office back **on the
closing bell only**, not when the swarm leaves — an office still wrong twenty
seconds later is funnier than one that snaps back.

What they may touch, and the reason each of the rest is excluded:

| Target | Act |
|---|---|
| `TRC_Bin` (4) | tipped over |
| `PLT_PottedPlant` (2) | tipped over |
| `FAN_DeskFan` (4) | swept off the desk |
| `CLC_Calculator` (4) | swept off the desk |
| `MSE_Mouse` (4) | swept off the desk |

- **`CHR_Chair` — excluded.** `ChairService` turns every chair into a physics
  `VehicleSeat` with an `AlignOrientation` named `CHR_Upright` holding it level.
  Tipping one would fight that constraint and either look broken or snap back
  instantly. Chairs are somebody else's system.
- **`CRT_Monitor` / `CRT_Screen` / `KBD_Keyboard` — excluded.** The live
  terminal. Knocking a player's screen over is taking their controls away,
  which is the one thing this event must not do.
- **`PHN_DeskPhone` — excluded.** `Interactables` owns it; it is how you answer
  a call.
- **Players — still non-colliding.** The original call was right and is worth
  restating: four people shoved off their chairs by eight interns is not funny
  twice.

18 targets found in the placed map, which is the full set.

### ✅ THE COLOUR BUDGET — cosmetics stop stealing blessings
The dilution flagged in HANDOFF §8/§8b is fixed rather than accepted.

Cosmetic events were ordinary `FORTUNE_EVENTS` rows with an unrecognised
`kind`, which put them in the **blessing pool** where each one could fire
*instead of* a real blessing. One row (the interns) was a 17% dilution. The
comedy slate would have been 60% — six times in ten a blessing lands as
nothing, the game feels stingier, and no single change explains why.

`Config.COLOUR` + `Config.COLOUR_EVENTS` are a second pot with their own clock,
gap and telegraph. `Fortune:_tickColour` runs **before** the `self.pending`
early return, so a Fortune event sitting in telegraph cannot block the office
being funny. It never touches `sinceLast`. Announcements keep the `FORTUNE_`
id prefix so Alerts and SetPieces needed no changes at all.

`INTERN_SWARM` **moved** out of `FORTUNE_EVENTS` into `COLOUR_EVENTS`, and the
old row is stripped by id rather than left behind — two rows with the same id
would both be rollable and the stale one would go on doing the exact damage the
new budget exists to stop.

Colour tuning: `PER_DAY 2.4`, `MIN_GAP 16`, `TELEGRAPH 2.5`. Deliberately more
frequent and shorter-fused than Fortune, because these cost nothing.

### ✅ Two new Fortune effects
- **`wire`** — THE WIRE has two outcomes and the choice is not Fortune's: it
  depends on whether the SEC agent is on the floor at that moment, which only
  SetPieces knows. Fortune **asks**, through `Fortune:setCaughtHook`, which
  `Main` wires to `sp.scene == "SEC"`. Same one-way shape as
  `setPieces:setDoorHandler`. With no hook wired she always gets through, which
  is the safe failure — a free payout beats an unexplained penalty. It adds
  Heat either way, on Andrew's note, which closes the one event in the slate
  that was pure upside for committing a crime.
- **`drain`** — a charge **per second** for `duration`, endable early by
  `Fortune:stopDrain()`. THE MONEY GUN's joke is the meter running while four
  people decide whose job it is to get up, and a lump sum has no meter.

### ⚠️ Heat keys are real keys, and a wrong one is silent
First pass used `"OFFSHORE"` and `"BRIBE"`. The actual keys are
`OFFSHORE_MOVE` and `BRIBE_REGULATOR`. `Heat:add` warns and returns for
anything it does not recognise — so the event would have fired, the banner
would have appeared, and **no Heat would ever have been added.** Caught before
it shipped by reading `Config.HEAT_SOURCES` instead of trusting the name.
Added `COFFEE_SPITE = 5` for the coffee run, so the banner can say honestly
what the Heat was for.

### ✅ Batch 7 — the second slate's props
`assets/blender/props/event_kit.py`, seven props, 27 MeshParts, 0.29 MB:
`CON_Cone`, `SGN_OutOfOrder`, `MOP_Mop`, `WET_Sign`, `TRY_CoffeeTray`,
`PIZ_PizzaBox`, `TIE_Tie`. Import set at
`assets/export/EventKit/_BrokeStreet_EventKit.fbx`; sheet at
`assets/preview/_EVENT_KIT.png`. `PropColors` regenerated: **560 objects**.

Two needed a second pass, both the same mistake — a prop that is *correct* but
does not *read*:
- **The mop** stood in the bucket, which hid its head inside an opaque tub and
  left "a stick in a bucket". The head is now on the floor with the handle
  rising out of it, plus a wet patch.
- **The tie** was seven cubes with a sine width profile. At 1.2 studs the gaps
  between them were larger than the width change, so it rendered as a red totem
  pole. One cube with `bs.taper` on it: 2 objects, 18 faces, reads instantly.

### ✅ MEASURED — all of the above now runs, 2026-09-28
Rojo reconnected, Batch 7 imported (7 props, 27 parts, **coloured 558,
MISSED 0**, nothing unclaimed), and the whole pass verified in a playtest.

Startup, with no warnings:
```
[Fortune] 16 fortune + 7 market + 10 colour events, all classified
```

**The short people**, 8 released against 18 permitted targets:
```
day one    18 of 18 disturbed
           TRC_Bin        moved 0.62  up=0.08   (tipped on its side)
           FAN_DeskFan    moved 3.95  up=-0.12  (swept onto the floor)
           MSE_Mouse      moved 4.06  up=0.12
           CLC_Calculator moved 3.92  up=0.10
the bell   0 still wrong, 0 interns left
day two    10 disturbed again — targets re-arm
```
That last line is the one worth keeping: `_chaosRestore` resets `done` as well
as the pivot, so the swarm is not a one-shot that quietly stops working after
the first day.

**The colour budget** — `triggerColour("CHIMP")` fired and Fortune's own
`sinceLast` was untouched, which is the entire point of the second pot.

**`wire`** — no SEC scene running, so she got through: **+$6,300** to the bank
and **Heat 12**, which is `OFFSHORE_MOVE` exactly as configured. The Heat key
fix is confirmed live rather than by reading.

**`drain`** — **$1,000 charged over 3 seconds** while running, then
`stopDrain()` and **$0 over the next 3**. The meter runs and it can be stopped,
which is the whole interaction.

### Noticed while reading the startup log
`[Interactables] DESK_FLIP TraderStation_* found in world (4)` — **desk
flipping already exists as a player toy.** Worth knowing before building
anything in that direction: the interns knocking bins and desk dressing over
complements it rather than duplicating it, and "flipping desks" as an intern
behaviour would collide with a prompt players already have.

### 🔴 STILL NOT BUILT
The events announce; for most of them nothing walks in yet.

- `SetPieces` scenes for `POOL_PARTY`, `CHIMP`, `CHIMP_BACK`, `GOLDFISH`,
  `BULL_DRESSED`, `CHAIR_THIEF`, `WIRE`, `PEN_PITCH`
- client effects for `WET_FLOOR`, `LIGHTS_OUT`, `TROUSERS`
- `Interactables` prompts and payouts for `PEN_PITCH` and `COFFEE_RUN`
- `BATHROOM`'s `accuse` follow-up banner, and its better version (shutting the
  bathroom takes the toilet newspaper off the floor — needs News to grow a way
  to disable a surface)
- Batch 6 is still **six props short** in the place; see the entry below

### ⚠️ THE ROJO PLUGIN DISCONNECTS EVERY TIME A PLAYTEST STARTS
Not a one-off. Measured three times now: `rojo serve` keeps answering on 34890
the whole session, but the **Studio plugin drops its connection when Play
begins** and does not come back on Stop. Everything edited after that point sits
on disk and never reaches the place.

It is a silent failure with a misleading symptom — the playtest runs the OLD
module and behaves plausibly, so it reads as "my change did not work" rather
than "my change is not there". That is exactly how the first intern test
produced 8 interns out, 0 moving, 0 props tipped and sent me looking for a bug
in code that was never running.

**The check, before trusting any playtest result:**
```lua
-- Edit mode. Compare against the file on disk.
for _, d in ipairs(game:GetService("ServerScriptService"):GetDescendants()) do
    if d.Name == "SetPieces" then print(#d.Source) end
end
```
If the byte count does not match `wc -c src/server/Services/SetPieces.luau`,
reconnect before doing anything else.

**Working order:** connect → edit → confirm the sync landed → playtest →
**reconnect** → next edit.

### ✅ The cosmetic scenes — written, NOT yet verified
`SetPieces` now acts out the colour slate. Written against the placed map and
synced to disk; **none of it has run**, because of the disconnect above.

| Event | What happens |
|---|---|
| `POOL_PARTY` | six props placed in a cluster right of centre, plus sunglasses on the bull, 30s |
| `BULL_DRESSED` | the sunglasses alone, and they stay until the bell |
| `CHIMP` / `CHIMP_BACK` | glides the length of the room at z=16; the callback wears `TIE_Tie` |
| `GOLDFISH` | bowl onto a random desk top, one intern walks over, `FSH_Fish` destroyed |
| `CHAIR_THIEF` | an intern takes a real `CHR_VehicleSeat` and sits in it |
| `WET_FLOOR` | mop, bucket and A-frame placed; clients drop character friction |
| `LIGHTS_OUT` | a `ColorCorrectionEffect`, ramped down and back |
| `TROUSERS` | one random player loses their Pants and their legs go skin-coloured |

Decisions in there worth not undoing:

- **The floor coordinates were measured, not chosen.** A box-cast sweep of the
  room on a 6-stud grid found volumes with nothing already in them; the pool
  cluster sits in that clear space where all four stations can see it.
- **The bull's sunglasses are positioned off `BUL_Face`**, the MeshPart that
  actually carries the eyes, rather than off a hand-written offset. If the
  statue is ever moved or re-imported they stay on its face.
- **These scenes do not take the single-scene lock.** It exists so two visitors
  do not walk out of the lift at once. A flamingo does not walk out of
  anything, and there is no reason a pool party cannot happen during an SEC
  visit.
- **`LIGHTS_OUT` is a ColorCorrectionEffect, not a Lighting change.** It is one
  instance to add and remove so there is nothing to restore wrongly; it dims the
  **neon ceiling panels**, which a Lighting change does not (neon ignores
  ambient, and an office whose ceiling still glows has not had its lights go
  out); and `Menu.luau` already owns a Lighting BlurEffect, so staying out of
  Lighting keeps the two lanes from overwriting each other.
- **Every client effect restores from a SAVED value, including nil.** Writing
  `CustomPhysicalProperties` back to a constant because that is what it looked
  like is how one lane's temporary effect permanently changes another's setting.
- **`dressToken` / `chimpToken` guard the timed removals.** A scene still
  counting down when the bell rings must not reach into the next day and delete
  that day's dressing, which a bare `task.delay` would do.

### The Rojo trap that cost a full test cycle
**Rojo's Studio plugin dropped its connection partway through this session.**
`Textures`, `PropColors` and `InteractDefs` all synced; `SetPieces` did not, and
a playtest against it silently ran the OLD module — which is why the first
intern test showed 8 interns out, 0 moving and 0 props tipped. That was the old
code, not a bug in the new code.

**So none of the above has run once.** It needs `Plugins → Rojo → Connect`, then
a fresh playtest.

How to tell it synced before trusting a test:
```lua
-- in Edit, after connecting
for _, d in ipairs(game:GetService("ServerScriptService"):GetDescendants()) do
    if d.Name == "SetPieces" then print(d.Source:find("_chaosDo") ~= nil) end
end
```

Also still to build, so the events currently **announce and nothing walks in**:
- `SetPieces` scenes for `POOL_PARTY`, `CHIMP`, `CHIMP_BACK`, `GOLDFISH`,
  `BULL_DRESSED`, `CHAIR_THIEF`, `WIRE`, `PEN_PITCH`
- client effects for `WET_FLOOR`, `LIGHTS_OUT`, `TROUSERS`
- `Interactables` prompts and payouts for `PEN_PITCH` and `COFFEE_RUN`
- `BATHROOM`'s `accuse` follow-up banner, and its better version (shutting the
  bathroom takes the toilet newspaper off the floor — needs News to grow a way
  to disable a surface)
- Batch 7 is **not imported** yet

---

## The currency, and what the first import surfaced — 2026-09-27

Andrew, looking at the imported props in a playtest: *"All in the game,
though boat appears to have a hole in it? I cannot tell to be honest. The cash
needs a face structure by the way, we haven't established that yet though. We
can include stonk street on it or something too."*

Both real. Both fixed. A third problem turned up on the way.

### ✅ The boat did have a hole — the bow was never capped
`loft()` in `fbi_boat.py` capped the **stern** and not the bow. The bow station
is a fine 0.6-wide, 3.9-tall five-sided section, and it was left open — so you
looked straight down the inside of the hull and out at the transom, which lit
up as a pale rectangle floating inside the bow. It reads as a hole because it
is one.

Two more of the same family, found while fixing it:

- **The hull and the deck were zero-thickness surfaces.** A loft has no
  thickness, and **Roblox renders MeshParts single-sided**, so both vanished
  when seen from their back face — you could look down through the deck into
  the hull. Both now solidify (hull 0.16, deck 0.13) with `offset = 0`, which
  thickens both ways by half and therefore does not depend on which way
  `recalc_face_normals` happened to orient an open shell.
- **Solidifying the hull then buried the sheer stripe.** The trim was placed at
  `x * 1.004`, and solidify moved the hull's outer face out by 0.08 everywhere.
  A 0.4% scale only clears 0.08 when |x| is over 8 studs — i.e. nowhere on this
  boat, so the whole navy stripe was inside the hull and only peeked out at the
  bow. Trim now sits proud by a **constant** 0.13, which clears at every
  station including the fine ones forward.

**Take-away for any future lofted shell:** cap both ends, give it thickness,
and place trim by a constant offset rather than a scale factor.

### ✅ The cash had no face art at all, and the brand was wrong
Two separate problems that looked like one.

**The brand.** Every note and every certificate read BROKE STREET and BROKE
BUCKS. The game is STONK STREET. Internal ids, datastore keys and the repo name
stay as they are; the things a **player reads** do not. Notes are now STONK
STREET RESERVE NOTEs in STONK DOLLARS, serials prefixed `SS`, certificates
reissued to match. `BACKED BY ABSOLUTELY NOTHING` stays — it is the best line
on the note.

**The face structure, which genuinely did not exist.** The bill art was only
ever wired to the **money gun** (`Interact.client` sets `Textures.Bills["100"]`
on notes flying through the air). Every *static* cash prop in the game —
`CSK_*Face`, `BRF_CashFace`, `CSH_Bills`, `CSH_OutBills` and the new
`WIR_Faces` — was a flat green rectangle with nothing on it.

So `bundle_*.png` is new: **the top note of a banded brick, with a printed
paper currency strap across it.** A strap is what makes a stack of paper read
as money rather than as a green box, and it is the only part of the design that
survives being seen from six studs away.

Which prop gets which is a **geometry** question, not a taste one, and it is
wired in `Textures.CashFaces`:

- `CSK_Band` and `CSK_Brick` already carry **real strap geometry**
  (`CSK_BandStrap`, `CSK_BrickWrap`). A printed strap on top of those would be
  a second strap crossing the first at whatever angle the decal landed. They
  get the plain bill. So do `CSK_Single`, `CSK_Pile`, `CSH_Bills` and
  `CSH_OutBills`, which are loose notes.
- `BRF_CashFace` and `WIR_Face01..14` are unstrapped bundles. They are what the
  bundle art was drawn for.

The layout of the bundle art is also strap-first: the first version drew a
centred note and dropped the strap on at 30% width, which put it straight
through the word STREET — the brand was the one thing the strap hid. Note
content is now centred on the area **left over** beside the strap.

Legibility drove the rest. A note on a desk prop is ~64 px on screen, so the
title moved into a **solid ink bar with paper-coloured text** (thin serif on
pale paper was invisible), the corner denominations got oversized on their own
paper counters, and the bull's horns were thickened — at bundle size the old
0.008h tip was under a pixel and the horns rendered as two diagonal scratches
escaping the medallion.

**All twelve images re-uploaded**; real ids are in `src/shared/Textures.luau`.
`Textures.applyCash(root)` does the dressing and picks the face by **largest
outward-facing area**, not by direction — the imported MeshParts carry a baked
rotation, so a flat face is often `Top` or `Right` in part-local terms and a
direction-based picker lands the art on a 0.02-stud edge. That exact bug
already cost this project a black quota board once.

Verified as a dry run in the **Server** datamodel during the playtest (so it is
discarded on stop and changes nothing): 4 parts dressed in Workspace,
`BRF_CashFace 2.78 x 0.03 x 1.86 -> Top`, `CSH_Bills -> Top`,
`CSH_OutBills -> Top`. The picker is choosing correctly.

### ⚠️ `WIR_Faces` was one merged part and a Texture cannot sit on it
Found by that dry run, and it was mine. The fourteen bundle faces on the
courier's panel were joined into a single `WIR_Faces` MeshPart. Measured in the
place: **2.65 x 1.60 x 1.07** — that is a bounding **box** around a curve, with
no flat face at all. The picker duly chose `Front` (area 4.24) and the note art
would have projected across the whole panel at a meaningless angle.

Split into `WIR_Face01`..`WIR_Face14`, each flat, each facing its own outward
radial. This is the rule-7 exception ("anything that needs a live UI must be
its own flat MeshPart") — a decal is the same case as a SurfaceGui.
`Textures.CashFacePrefixes` matches them by the `WIR_Face` prefix so the map
does not carry fourteen near-identical lines.

The face is also now cut to the **note's own 2.13:1 aspect** rather than the
bundle's 1.54:1. A banknote is a shape people know, and a decal stretched onto
the wrong rectangle makes a short fat one. The leftover cream above and below
reads as the stack the top note is sitting on, which is what it is.

### ✅ NO UPLOADED IMAGE HAD EVER RENDERED IN THIS PLACE — fixed
Surfaced by importing the new note art, but **it is not new and it is not
caused by the new art.** Andrew saw Studio complain:

> The experience doesn't have access permission to use asset id
> 120568023806380. Click to share access (x2)

She shared the ids. It still fails. Measured at **runtime** in a playtest,
which is the only place asset permissions are properly evaluated:

```
ROBLOX_STOCK  (public asset)      Success
NEW_NOTE      114298320282654     Failure
NEW_BUNDLE    120568023806380     Failure
NEW_CERT_S7   120969863275599     Failure
OLD_BILL      126181979960733     Failure   <-- predates today
OLD_CERT_S7   119326741098449     Failure   <-- predates today
```

**The old currency and the old wall certificates fail too.** They have been in
`Textures.luau` since the art pass, described there as "already uploaded", and
they have never actually loaded. The money gun has been firing blank parts and
the framed certificates have been blank boards, and nobody checked because a
failed texture is silent — it just renders as nothing, exactly like a prop that
has not been dressed yet.

**Root cause.** `game.CreatorType` is **Group**, `game.CreatorId` is
**OWNER_GROUP_ID** — the place belongs to a group. Every one of these images was
uploaded to a *personal* account. Roblox requires an asset used in a group
experience to be owned by the group, or explicitly granted to that experience,
and a per-asset grant is evidently not sticking here.

This also explains the thing that looks contradictory: the **meshes work
fine** — the boat, the chimp, all 111 MeshParts render. Studio's 3D Importer
uploads under the **place's owner**, so the meshes went to the group. Only the
images, which were uploaded through a personal-account path, did not.

**The fix is ownership, not permissions.** Re-upload the images through
Studio's own **Asset Manager** (View → Asset Manager → Images → Add Images)
with the group place open, which uploads them to the group. Then no grant is
needed and the whole class of problem goes away. Files to add:

```
assets/textures/bill_100.png
assets/textures/bundle_100.png
assets/textures/cert_0.png … cert_3.png
```

Then put the new ids in `src/shared/Textures.luau` (`Note`, `NoteBundle`,
`Certificates`). Nothing else has to change — `Textures.applyCash` is
idempotent, so re-running it after the ids change just swaps the textures.

**Verify it, do not assume it.** The check is a `ContentProvider:PreloadAsync`
with the per-asset callback, **in a playtest**, asserting `Success`. Edit mode
reports `Failure` for private assets whether or not they are actually granted,
so an Edit-mode check proves nothing. The same rule `ASSETS.md` already states
for audio — *"verify every id loads before committing it… a dead id is silent,
and silence reads as not-implemented rather than as a bug"* — applies to images
and was never applied to them.

### ✅ …and the certificates were never applied either
Found while fixing the above. `Textures.Certificates` had four ids in it and
**was referenced from nowhere in `src/`.** The framed-certificate props carry
flat `FCT_Print` / `FCTS_Print` faces built as decal targets, and nothing has
ever put art on them — so even once the ids worked, the frames would still have
been blank. Exactly the same silent failure as the cash, two files apart.

`Textures.applyCertificates(root)` now does it, same shape as `applyCash`. Four
images against eight frames on the wall, assigned by **cycling in sorted-path
order** rather than at random: the wall looks the same every time, two runs
never disagree, and no frame is left blank when there are more frames than
images. Sorting by full path is what makes it deterministic —
`GetDescendants` order is not guaranteed stable across sessions.

Both passes now share one `pickFace` helper instead of two copies of the
largest-outward-area logic.

### Resolution, measured
Images re-uploaded through **Asset Manager** with the group place open, so they
are group-owned. Verified at **runtime in a playtest**, which is the only place
asset permissions are real:

```
Success   NEW_note        113400738484573
Success   NEW_bundle      140367103316385
Success   NEW_cert0_S7     76361777319995
Success   NEW_cert1_EOM    90404631111394
Success   NEW_cert2_TopP   75691138266647
Success   NEW_cert3_Adv   135054215978769
Success   CONTROL_public    6073763717
Failure   OLD_note        114298320282654   <-- personal-account id, still dead
```

The old id still failing beside the new ones passing is the proof: it was
ownership, not the art and not the code.

Dressing pass then run in **Edit** across ServerStorage and Workspace:
`cash faces 31, certificates 8, stale textures 0`. Samples read back:
`CSH_Bills CashFace face=Top`, `FCT_Print CertFace face=Front` — the
largest-outward-area picker is choosing correctly on both.

### ✅ Four denominations collapsed to one note
Andrew: *"we do not need denominations really, one is just fine unless you
see a purpose for physical cash other than the money gun, money counter, money
belt, and anything else that might come up."*

Checked before removing them, and she is right. `Textures.Bills` was keyed
100 / 1K / 10K / 100K and the header claimed they were "colour-coded so a
stack's value is legible across the room" — but **nothing in the game has ever
read a value off a stack.** Physical cash here is the money gun, the counter,
the desk stacks, the briefcase and the belt on the courier: all dressing and
toys, none of it carrying a number. A grep of `src/` found exactly one
consumer, `Interact.client:327`, asking for `Bills["100"]`. The other three
were 3 uploads, 3 files and a branching lookup serving nothing.

Now `Textures.Note` and `Textures.NoteBundle`, one each. Green, because every
cash mesh in the game is already `money_green` and the paper should match the
parts underneath.

The other three colourways stay in `make_textures.py` as **data, not dead
code** — a `COLOURWAYS` dict with a `BUILD` list selecting which to generate.
If a second note is ever wanted it is one key in `BUILD`, one upload and one
field in `Textures.luau`.

### ✅ Every note the money gun has ever fired was squashed 18%
Found while removing the denominations. `InteractDefs.BILL` was
`Vector3.new(0.78, 0.02, 0.30)` with the comment *"2.6:1, the Broke Buck
artwork's own ratio"*. The artwork is **512 x 240 = 2.13:1**, and always was —
the comment was wrong when it was written, so every bill in every spray has
been stretched along its length by 18%. Now `0.78 x 0.366`.

Worth noting as a pattern: a comment asserting a measurement is not a
measurement. This one survived because it sounded specific.

### 🔴 Six of the seventeen props are missing from the place
The prop scan found `BAL BOT CHM FLM FSH LNG SHK SNR SOU UMB WIR` and **not**
`COO CYM PEN RNG SUN TPT`. That is not a random six.

`bundle.py` lays props out on a 5-wide grid at 22-stud spacing, alphabetically.
The missing six are exactly **grid columns 3 and 4** — x = 66 and x = 88 — for
all three rows:

```
col      0        1        2        3        4
row 0   BAL      BOT      CHM     [COO]    [CYM]
row 1   FLM      FSH      LNG     [PEN]    [RNG]
row 2   SHK      SNR      SOU     [SUN]    [TPT]
row 3   UMB      WIR
```

So the right-hand third of the import grid did not make it in — deleted with a
drag-select, or the import was cut short. Re-importing
`assets/export/EventProps/_BrokeStreet_EventProps.fbx` brings them back;
**delete the existing event-prop Models first or you get duplicates**, which is
the same warning `ASSETS.md` gives for the all-props bundle.

The bundle has since been rebuilt anyway (boat fix + the `WIR_Face` split), so
it is now **111 MeshParts, 1.55 MB** and a fresh import is needed regardless.

### Also
- **`PropColors.apply` is called from nowhere in `src/`.** It is a one-off
  Edit-mode pass, not a runtime one, and `Textures.applyCash` is the same shape
  deliberately — dressing is baked into the place, not re-applied on every
  join. Worth knowing before someone wires either into `Main`.
- Studio was **in Play mode** for this whole session, so nothing was written to
  the `Edit` datamodel. `applyCash` still needs one Edit-mode run against the
  placed props, after the re-import.
- `make_textures.py` now also emits its own contact sheets (`_BILLS.png`,
  `_BUNDLES.png`, `_TEXTURES.png`) instead of them being built by hand
  somewhere and checked in.

---

## Event props, Batch 6 — 2026-09-27 (the events lane: assets)

Seventeen props built for the event slate in `docs/notes/HANDOFF_EVENTS.md`. **Assets
only — no event code was wired.** Everything below is modelled, exported,
colour-mapped and bundled; the Fortune rows, the `SetPieces` scenes and the
Studio rigs are still to do, and "What is NOT done" at the end of this entry
lists exactly what.

Full manifest: `assets/ASSETS.md`, "Batch 6".
Review them as a set: `assets/preview/_EVENT_PROPS.png`.
One Studio import: `assets/export/EventProps/_BrokeStreet_EventProps.fbx`
(17 props, 98 MeshParts, 1.50 MB, no duplicates against Batches 1–5).

### ⚠️ The handoff's asset plan was wrong, and following it would have failed
`docs/notes/HANDOFF_EVENTS.md` §7 routes most of these props through **Cube 3D**
(`generate_mesh` / `generate_procedural_model`) and reserves Blender for the
chimp and the boat. `assets/ASSETS.md` has said since Batch 1 that Cube 3D
**fails server-side here** (`Failed to fetch image for model generation`) and
that Blender is the only pipeline. The manifest is right; the handoff is stale.
Everything in this batch is Blender. **Do not re-plan props around Cube 3D.**

### Four judgement calls made against the spec, and why

**1. The chimp does not walk. It glides.**
The handoff says to rig it as a Humanoid so `SetPieces:_walk` drives it. It is
on *rollerblades*. A walk cycle on a skater is wrong twice — wrong for the
joke, and it fights the skates. `CHM_Chimp` is therefore a single rigid model
in a skating stance, welded to an invisible R15 rig whose root `_walk` still
moves exactly as before. Nothing animates; the pose does the work. Kill the
`Animate` LocalScript on that rig.

**2. There is no separate rollerblade asset.**
The spec lists `RLB_` rollerblades as a prop. They only ever appear on this one
chimp and have to sit on these feet in this stance to within a few hundredths
of a stud. Shipping them loose means fitting them twice and getting it wrong
once, so they are `CHM_SkateBoot` / `CHM_SkateFrame` / `CHM_SkateWheels`,
inside the chimp.

**3. THE POOL PARTY got five props, not two.**
The spec lists a flamingo and sunglasses. One flamingo alone on the carpet
reads as a toy somebody left behind. A ring float, a parasol, a sun lounger and
an open cooler read as *a pool party that has arrived in a room with no pool in
it*, which is the actual joke and the thing four people on a call would say
something out loud about. The parasol at 7.1 studs is the one you see from
across the floor.

**4. THE FBI BOAT is a patrol boat, not a yacht.**
The film beat is the Feds boarding the yacht. A yacht puts the player on the
winning side of the frame at the exact moment the run has ended in collapse. A
patrol boat arriving is the same beat pointed the right way: not your boat, the
one coming for you. The red-and-blue light bar does more work than any other
forty faces in the asset.

### Measured, not guessed
- **Sunglasses vs the bull.** Sized off `bull_statue.py`: eyes at (±0.50, −2.86,
  2.94), brow blob 1.06 wide. Lenses are centred at ±0.44 with a 0.58 width, so
  the 1.44 span overhangs a 1.06 brow by ~0.19 a side — which is what sunglasses
  do on a face narrower than the frame. The weld line is in the script.
- **Scale everywhere else** is 0.28 m per stud, from the 6.27-stud player
  against a 1.75 m human. Band instruments are sized against the **6.95-stud NPC
  rigs**, not the player, per `SetPieces`.
- **Two props are deliberately oversized.** A real pen is 0.50 studs and a real
  fishbowl 0.71 — both vanish on a 6-stud desk seen from standing height. Built
  at 1.05 and 1.28. The pen's first pass at a 4.5:1 aspect read as a cigar; it
  is 6.7:1 now against a real pen's ~13:1.

### Origins are not all on the floor in this batch, and that is new
Batches 1–5 were furniture, so "origin where it rests" always meant the floor.
Half of Batch 6 is **worn or held**: the trumpet's origin is its mouthpiece, the
sunglasses' is the bridge, the cash panel's is the centre of a torso, the boat's
is the **waterline** (keel 1.75 below y=0, so it drops onto a water plane with
no offset maths). The table in `ASSETS.md` is the reference and every script
docstring repeats its own weld line.

### ✅ `PropColors.luau` had no generator
`ASSETS.md` has always said that file is generated from `assets/colormap/*.json`
and must never be hand-edited — but the generator was never committed. Adding 98
objects meant hand-editing 400 lines or guessing. It is now
**`python assets/propcolors.py`**. Regenerated clean: **422 → 520 objects, zero
lost**, 10 glassy, 1 translucent.

It also adds `PropColors.Translucent` — parts that are not glass-coloured but
still must be seen through. Rule: any name ending `_Water`. It exists because an
opaque water disc on the fishbowl hid the fish, which is the entire point of
that prop.

### ✅ Preview framing under-framed every long thin prop
`bs._frame` puts the camera at 3.0 × the bbox **diagonal**/2. For a roughly
cubic prop the diagonal is much larger than any single extent, so it frames.
For a pen, a boat or a parasol the diagonal ≈ the length, and half the prop
falls outside the frame — the first pen render was cropped and I nearly "fixed"
geometry that was fine. `build()` and `render_preview()` now take `pad`;
defaults are unchanged, so no existing preview moved.

### ⚠️ Three modelling traps, all of which produced a preview that looked fine
1. **`bmesh` face centres are LOCAL.** `cut_above(bowl, world_z)` cut nothing —
   the threshold landed above the sphere's own top — and the fishbowl shipped as
   a sealed ball that still looked like a plausible glass object. Subtract the
   object origin.
2. **`bs.taper` only ever narrows toward the HIGH end of an axis.** Tapering a
   cylinder to make a pen nib gave a nib flaring outward like a trumpet. Use a
   real cone primitive, rotated.
3. **Mirroring vertices flips face winding.** The cymbal pair was first built by
   mirroring the lower plate in Z. That renders **inside-out in Roblox** while
   looking perfect in Eevee, which does not cull backfaces — and the `NEGSCALE`
   guard in `bs.build()` cannot catch it, because the object's matrix
   determinant is unchanged. Build both mirror profiles directly from the sign.
   **This is a real hole in the guard**: it checks matrices, not vertex data.

### Also caught
- A cube rotated by `Rz(a)` maps its local −Y (its front) to `(sin a, −cos a)`,
  which is the outward radial at angle a. So a panel wrapped round a torso yaws
  by **+a**, not −a. Built with −a, `WIR_CashTape` mirrored every bundle about
  the centreline and exploded into loose bricks facing the wrong way.
- `(1.0 - d) ** 1.6` with `d > 1` is a **complex number** in Python and takes
  the whole build down. Clamp before the power. Cost one build of the cymbals.

### What is NOT done — the next person's list
- **No event code.** No `Config.FORTUNE_EVENTS` rows, no `Config.EVENT_TIERS`
  entries, no `SetPieces` scenes, no `Interactables` prompt for the pen. Adding a
  row without a tier makes `Fortune.new` warn at startup and treats it as MAJOR.
- **Nothing is imported into Studio yet.** The FBX is built and waiting.
  `PropColors.apply` will colour it once it is in — and remember `require()`
  caches by ModuleScript identity, so clone the module to force re-evaluation of
  the updated `PropColors` in a session that already required the old one.
- **No rigs.** DAD'S HERE (cardigan), THE SWISS BANKER, THE HELICOPTER's
  dishevelled boss, the band members, the courier for THE WIRE and the two FBI
  agents are all Studio `Edit`-datamodel builds. `ServerStorage.SetPieces` has
  four worked examples.
- **No audio.** THE CHANT's loop, the band's loop, the helicopter's rotor and
  impact. Every id must be verified to load (`PreloadAsync`, check `IsLoaded`
  and `TimeLength`) before it is committed — a dead id is silent, and silence
  reads as "not implemented" rather than as a bug.
- **No water for the boat.** Terrain or a textured plane; the boat's origin is
  already the waterline so it drops straight on.
- **No decals.** `BOT_Nameplate` and `WIR_Faces` are flat MeshParts waiting for
  art; the bill textures in `assets/textures/bill_*.png` already exist.

---

## Display names on the notifications — 2026-09-27 (lane C)

Andrew: the banners were shouting usernames. `OWNERNAME RUBBED THE BULL`
should be `BEACON RUBBED THE BULL`.

### ✅ 🟡 New `src/shared/Names.luau`, and six surfaces routed through it
`DisplayName` was used **nowhere** in the codebase before this.

The thing that makes this more than a find-and-replace is that `Player.Name`
is doing two completely different jobs, and only one of them should change:

  * **Identity.** Open positions in `Trade`, jail state and heat attribution in
    `Heat`, saved profiles, the party roster — all keyed on the username. That
    is correct and must stay, because **display names are not unique**. Two
    people in one server can both be "Jordan"; key a portfolio or a jail cell
    on that and they share it.
  * **A label.** Everything on a banner, a card, the heat meter or a phone.

So the rule is **key on the username, render the display name**, converting as
late as possible. `Names.of(player)` for when a Player is in hand,
`Names.forUser(username)` for the many payloads that carry a name as a string,
and `Names.upperForUser` for the shouty ones. A username that belongs to nobody
in the server comes back unchanged — a banner reading someone's username beats
a banner reading `nil`, and a departed player's display name is not recoverable
without a web call this does not need.

Converted, all display-only:

| where | what it says |
|---|---|
| `Fortune` bull rub | `%s RUBBED THE BULL` on the event banner |
| `DeskCalls` | the `{PLAYER}` substitution — the caller says your name aloud |
| `Alerts` arrest | "X is under arrest", "walking towards X", "X is in holding" |
| `Alerts` debrief | the Best and Worst trade lines on the day card |
| `HUDPanel` | the heat-move attribution tag |
| `Interact` | the basketball streak board footer |

`Fortune.bullBy` still stores the username, as do all the keys above it.
Nothing in `Trade`, `Heat`, `Save` or `Party` was touched.

**Measured live**, username `OwnerName` / display name `Beacon`, with the
bull rubbed through the real service via the `BS_Debug` hook:

```
banner Big label:  "BEACON RUBBED THE BULL"      (was OWNERNAME ...)
arrest line:       "BEACON is under arrest."
debrief best:      "Best: Beacon  BTC  +$1,200"
heat tag:          "BEACON"
departed player:   Names.forUser("SomeoneWhoLeft") -> "SomeoneWhoLeft"
nil / empty:       ""  (no error)
```

### ✅ The party roster too — but it needed a different mechanism
Done in the same pass, after checking. It could not use `Names.forUser` and the
reason is the interesting part.

**A lobby is cross-server, and that is the point of it** — the browser lists
parties held on other servers and the roster crosses in TeleportData.
`Names.forUser` resolves a username by looking up `Players:FindFirstChild`,
which only finds players in YOUR server, so on a browse row describing a party
somewhere else it would miss and silently fall back to the username — for
exactly the people a party browser exists to show you. Nothing wrong with the
feature; the label just cannot be resolved at render time.

So the display name **rides in the record**, next to the username, all the way
through the MemoryStore. Every place `Party` writes a member or a host now
writes both: create, join, host migration when the host leaves, solo, the
arrival fallback, `rosterOf` (which is what crosses in TeleportData), the lobby
view, and the public browse rows. `Menu` renders `display or name`.

**`namesOf()` was left alone and that matters.** It feeds `Round:startRun`,
which keys run state on usernames, and it still reads `m.name`. Verified
against the new roster shape:
```
namesOf({name="OwnerName", display="Beacon"}, {name="xX_trader_Xx", display="Jordan"})
  -> ["OwnerName", "xX_trader_Xx"]        usernames, as required
```

**Measured end to end** through the real `PartyRequest` / `PartyQuery` remotes,
username `OwnerName` / display `Beacon`:
```
PartyUpdate lobby:  hostName "OwnerName"   hostDisplay "Beacon"
            member  name     "OwnerName"   display     "Beacon"
host note renders:  "Host: Beacon. Only the host changes the difficulty."
member row renders: "Beacon"
browse row (via MemoryStore, the cross-server path):
            hostName "OwnerName"  hostDisplay "Beacon"  -> draws "Beacon"
```

Records written before this field existed come back with `display = nil` and
the client's `display or name` falls through to the username, so old lobbies in
the store degrade to the previous behaviour rather than to `nil`. Verified.

### Deliberately not converted
- **`Phone`'s avatar initial** takes the first letter of the username. It would
  read better off the display name, but the phone builds those avatars from
  caller names that are not players at all (Vinnie, the desk, the SEC), so it
  needs its own think rather than a blanket swap.

---

## Dismount and the banner, properly this time — 2026-09-27 (lane C)

### ✅ 🔴 Getting out of a chair threw it across the room
`ChairService`. Not physics. **The settle code was teleporting it.**

The exit path ends by re-anchoring the chair, and it did that with

```lua
local p = seat.Position
chair:PivotTo(CFrame.new(p.X, homeY, p.Z) * CFrame.Angles(0, yaw, 0))
```

`PivotTo` sets the MODEL PIVOT, and it was being handed the SEAT's position. A
chair whose pivot does not sit exactly under its seat therefore jumps by that
offset every single time anyone stands up. Measured on the live floor:

```
chair 1  pivot (-26.00, 0.00, -25.10)   seat (-25.93, 2.29, -13.11)   offset 11.99 studs
chair 2  pivot ( 20.00, 0.00,  -8.90)   seat ( 20.00, 2.38,  -9.05)   offset  0.15 studs
chair 3  pivot (-26.00, 0.00,  -8.90)   seat (-26.00, 2.38,  -9.05)   offset  0.15 studs
chair 4  pivot ( 20.00, 0.00, -25.10)   seat ( 20.00, 2.38, -24.95)   offset  0.15 studs
```

One chair threw itself twelve studs on every dismount; the other three crept
0.15 studs each time, forever. Far enough and it ends up inside a desk or off
the floor, which is the "it disappears".

A frame-by-frame trace makes it unambiguous — the jump lands on exactly the
tick the chair is anchored, with the velocity already at zero:

```
+0.28s  moved  0.00  speed 0.00  anch=false
+0.40s  moved  0.03  speed 0.00  anch=false     <- physics had already stopped it
+0.47s  moved 12.00  speed 0.00  anch=true      <- the PivotTo
```

The settle now reads the chair's OWN pivot and only corrects height and
levelling, so position and facing are left exactly where the player left them.

Two other things were wrong with the exit and are fixed alongside, because they
were real even though they were not the cause:
- It switched the brake, the swivel and the upright constraint all OFF and then
  waited **0.8s** before anchoring, giving any leftover drive a free run. The
  constraints now stay ON through the dismount — the drive constraint holding
  zero forward velocity IS the brake — and the delay is 0.35s.
- The resting spot is clamped into the floor rectangle, read off the Floor part
  rather than typed in. Anything below `FallenPartsDestroyHeight` (-500) is
  deleted, and a chair was lost that way during earlier testing.

**Measured after — five sit / drive / stand cycles, leaving at up to 23 studs/s:**
```
settle displacement  0.00 studs   (was 12.00)
upY 1.000, 13 parts intact, anchored 13/13, y = 0.00, every cycle
zero creep across all five
```

### ✅ 🟠 The notification blurb — the real cause, second attempt
The first fix was right about a real bug (`sub.TextWrapped = true` after
`Theme.text` had set TextScaled, clearing it) but it was not what Andrew was
looking at, and the banner still rendered its blurb over the world.

**The banner's size was written out twice and the two had drifted.** The
builder was raised to 124 tall so the blurb had room for two readable lines.
The slam animation that plays the banner in — a separate function, 500 lines
away — still tweened it to the old `760 x 92`. So every event arriving through
the slam path shrank the banner by 32px underneath labels laid out for the
taller box.

Measured before, with a real bull-rub event fired down the live remote:
```
banner abs size 710 x 86   (92 unscaled, at the 0.934 canvas scale)
Body text bottom 222.9  vs  banner bottom edge 215.0   -> OUTSIDE by 8
```

The size is now three constants at the top of the file — `EVENT_W`, `EVENT_H`,
and the pop overshoot — used by the builder and the animation, so they cannot
drift again. After, same event, same path:
```
banner abs size 710 x 115.9   Size prop {0,760},{0,124}
Label bottom 156.1 | Big 195.7 | Body 222.9   vs banner edge 244.8
worst overflow: 0.0 px
```

**The lesson is the one that keeps recurring in this file:** a layout number
written in two places will drift, and the symptom shows up somewhere that looks
like a text bug. `_buildCard` still writes `660 x 292` as a literal; if that
card ever misbehaves, look for a second copy of the number before looking at
the labels.

### Noticed, not mine
The console now carries a run of `The experience doesn't have access permission
to use asset id ...` for three ids (121056031164064, 134086212232496,
114298320282654), repeating. That started with the event-props batch in the
other lane, not with anything here — flagging it because it is new noise in
every boot log.

---

## Swivel, notifications and the glass — 2026-09-27 (lane C)

### ✅ 🟡 Turning was "a bit funky" — it had no weight and no coast
`ChairService`. The first build slammed the swivel constraint to the full turn
rate the frame you touched A or D and back to zero the frame you let go. A
chair that snaps to full spin and stops dead is not a swivel chair.

Two changes. The yaw rate now **chases** the steer input (`TURN_ACCEL`, about a
fifth of a second), and on release the commanded rate **decays** instead of
going to zero (`COAST_DECAY`), so the chair spins down over about three
seconds:

```
full steer 2.94 -> 2.14 -> 1.20 -> 0.68 -> 0.38 -> 0.21 -> 0.12 rad/s over 3s
```

`TURN_TORQUE` also went 1e4 -> 1e5. At 1e4 the constraint could not out-torque
the collider's own friction: a full-steer turn took 0.36s to reach even half
its target, which is most of what "funky" was. Still an order of magnitude
under the upright constraint, so righting always wins.

**The coast is a commanded decay, not real friction, and that is deliberate.**
Switching the constraint off on release and letting the floor do it was the
first attempt and it does not work on this chair: the 3-stud collider disc has
a big enough contact patch that rotational friction killed a 1.46 rad/s spin in
0.25s and an injected 5 rad/s shove before the next sample.

### ✅ 🟢 Drag to spin
New `src/client/ChairRide.client.luau`. While you are sitting in a chair, hold
**left mouse and drag sideways** and the chair spins with your hand, then
coasts down.

Left mouse is bound through ContextActionService above the camera's own
priority and returns Sink, because Roblox's default camera rotates on BOTH
buttons in third person — without that you would spin the chair and swing the
camera at once. Right-drag still rotates the camera normally, and the binding
is removed the moment you stand, so nothing is swallowed anywhere else.
Verified: bound at priority 3000 while seated, gone after standing.

**It sends a remote rather than shoving the physics, and that took three tries.**
Sitting gives this client network ownership, so the obvious build is to write
the assembly's angular velocity locally. That fails — ChairService keeps the
swivel constraint live to shape the coast, and it corrects any local write back
inside a frame (an injected 5 rad/s shove was gone before the next sample).
Making the server *infer* the shove instead — adopt any spin faster than the
one it commands — was worse: during a coast the physical rate always lags above
the commanded one, so the rule re-adopted the old value every frame and stalled
the decay at 0.06/s against the 0.8/s asked for. A `ChairSpin` remote says what
the client means instead of making the server guess. Clamped server-side, and
only accepted from the humanoid actually occupying that chair.

Measured end to end with a real player seated — the commanded rate and the
physical rate agree exactly:
```
flick -> cmd 2.35 / actual 2.35   then 1.48, 0.93, 0.60, 0.38, 0.24, 0.15, 0.10
upY 1.000 throughout
```

### ⚠️ A long detour worth recording: the character is ANCHORED in the menu
Most of an hour went into "the chair will not spin with a real player in it" —
commanding 3 rad/s at 1e8 torque produced exactly 0.00, while the same command
spun a dummy fine.

Neither the chair nor ownership was the problem. `MenuController.freezeCharacter`
anchors the HumanoidRootPart while the menu is up, and sitting welds the
character into the chair's assembly, so **the anchored HumanoidRootPart becomes
the assembly root and the whole chair goes immovable** — `AssemblyMass` reads
`inf`, which is the tell. Every chair test until then had been run from the
menu state.

Two lessons for anyone testing physics here: **start a run first**, and if an
assembly will not move, read `AssemblyRootPart` and `AssemblyMass` before
blaming the constraint. Also, one earlier "direct command produced 0.00"
reading was my own error — the service's Heartbeat loop rewrites the
constraint every frame, so a manual poke is erased before it can do anything.
Drive the rig through its own inputs, not by poking its constraints.

### ✅ 🟠 The notification blurb rendered outside the card
`Alerts.luau`, the event banner. The blurb hung below the gold border and over
the world.

`Theme.text` sets `TextWrapped = false` then `TextScaled = true`, in that order,
with a comment saying the order is load-bearing. `_buildEventBanner` then set
`sub.TextWrapped = true` on the next line, which flips **TextScaled back off** —
Roblox couples them. The label dropped to its raw TextSize, wrapped to more
lines than its 36px box holds, and overflowed, because a TextLabel does not clip
its own text.

TextScaled already implies wrapping, so the wrap that line was asking for was
there all along. Deleting it was the fix. **Fourth instance of this exact trap**
(the quota board's DAY counter, the two Interact labels, now this).

Measured after, in the 100px content box:
```
71 chars  -> bounds 678x23, bottom at y=87   FITS
99 chars  -> bounds 674x16, bottom at y=80   FITS
6 chars   -> bounds  83x33, bottom at y=97   FITS
smallest line height anywhere in the banner: 16px (floor is 14)
```

### ✅ 🟠 The camera walked out through the window wall
New `src/client/CameraBounds.client.luau`. Andrew's screenshot was taken from
out over the water looking back through the south glass at the whole office.

Roblox's Popper module nearly handles this already — it pulls the camera in
when something is between you and it — but it only counts a part as an occluder
if `Transparency < 0.25`. `BrokeStreet_Map.WindowWall.Glass` is a 110 x 8.2 slab
at z = -49 with Transparency 0.90. It is CanCollide true and stops the *player*
perfectly well; the camera is told to ignore it because it is see-through,
which is normally exactly right for a window.

No property fixes it. Dropping the glass under 0.25 makes it a frosted wall, and
the LocalTransparencyModifier trick runs the wrong way — Popper adds it to the
total, so it makes a part *less* occluding.

So the pull-in is done explicitly: after the default camera has run for the
frame (`RenderPriority.Camera + 1`), cast from the camera's focus out to where
it wants to be against a list of just the shell and the glass, and if the
segment crosses one, move the camera to just inside. Position only — the angle
the player chose is untouched, so it reads as sliding along the glass rather
than as the game grabbing the mouse.

An Include filter of 23 surfaces, not an Exclude of the character: excluding
everything else would have the camera snagging on desks, chairs and the bull,
which is the default camera's job and it already does it. The only thing this
adds is "you cannot leave the building". Measured:

```
straight out through the glass      clamped -> ( 0.0, 5.0, -48.2)  INSIDE
out and up at an angle              clamped -> ( 4.1, 5.8, -48.3)  INSIDE
out through the east wall           clamped -> (54.4, 5.0, -20.0)  INSIDE
up through the ceiling              clamped -> ( 0.0,11.4,   0.0)  INSIDE
normal indoor shot                  not clamped
standing in the jail at x=220       not clamped
```

Nothing is clamped when the ray misses, so the jail, the menu camera and
anywhere else outside the shell behave normally. It is a pull-in, not a box.

### Still wants a person
The drag-to-spin *feel* — `DRAG_GAIN` 0.010 rad/s per pixel and the 8 rad/s cap
— was tuned on numbers, not on a hand. Sit in a chair, flick it, and say
whether it wants to be heavier or lighter. Same for whether left-mouse is the
right button for it.

---

## The chairs — 2026-09-27 (lane C: sit, stay upright, drive)

`src/server/ChairService.server.luau`. Andrew: *"Everytime i sit the chair
falls horizontal and i cannot see if I can use movement controls while riding
chair because it is ... on the floor."*

Four separate bugs. Three of them were Roblox properties that fail **silently**
— no error, no warning, the wrong behaviour.

### ✅ 🔴 The chair was being held on its side ON PURPOSE
The upright constraint read:

```lua
align.PrimaryAxisOnly = true
align.PrimaryAxis = Vector3.yAxis
```

which looks like "keep my Y axis pointing up". It does not mean that.
**`PrimaryAxisOnly` always aligns the ATTACHMENT'S X AXIS**, and `PrimaryAxis`
is a helper that rewrites the constraint's own `CFrame` so the given vector
becomes the target axis. Setting it to `yAxis` silently turned `align.CFrame`
into a 90-degree rotation about Z — measured live as `0,-1,0, 1,0,-0, 0,0,1`
on a constraint that nothing in the codebase ever assigns a CFrame to.

So the constraint was holding the seat's **right** vector to world up. It was
not failing to keep the chair upright; it was actively pinning it on its side.

```
tilt it 40 deg, align enabled:   upY 0.595 -> 0.045 -> 0.000, angVel 0.0
```
A chair lying down on purpose, and holding itself there.

Fixed by pointing the attachment's X axis along the chair's up and the target's
X axis at world up, spelled out in both places instead of going through
`PrimaryAxis`. Same tilt test after: **upY 1.000 within half a second**.

### ✅ 🔴 It could never have been driven — there was no drive code
A VehicleSeat's `MaxSpeed`, `Torque` and `TurnSpeed` only do anything to
**wheels** (hinge motors the seat drives). This chair has none, so all three
were inert, and there was no other movement code in the file at all. WASD was
never going to do anything, upright or not.

What a VehicleSeat does still give you is `ThrottleFloat` and `SteerFloat`, set
by the occupant's client. Those now drive a `LinearVelocity` (Line mode, so
gravity and sideways slide stay ordinary physics, and zero throttle brakes) and
an `AngularVelocity` for the swivel. Constraints rather than direct
`AssemblyLinearVelocity` writes, deliberately: sitting hands network ownership
to the occupant's client, which would overwrite anything the server poked into a
velocity, whereas constraint **properties** replicate down and are honoured by
whoever is simulating.

### ✅ 🔴 `LinearVelocity.LineDirection` — a property that reads back a lie
The natural build is `RelativeTo = Attachment0` with a fixed `LineDirection` of
`(0,0,-1)`, so "forward" is the seat's own forward. It fails two ways on this
engine version, and the second one is genuinely nasty:

```
assign LineDirection AFTER  RelativeTo  ->  property reads 1, 0, 0   (assignment silently ignored)
assign LineDirection BEFORE RelativeTo  ->  property reads 0, 0,-1   but the SOLVER still uses 1, 0, 0
```

The second was measured on a seated chair, on clear floor, with zero spin:
velocity came out exactly along the seat's **+X RightVector** while
`lin.LineDirection` reported `(0, 0, -1)`. The property does not reflect what
the physics is doing.

That is what "drives sideways at exactly the right speed" was — and it cost
several rounds of measurement because the first fix (reordering the
assignments) made the property *look* right without changing the behaviour.

Fixed by never assigning `RelativeTo` at all — it stays at its default of
World, so neither quirk can trigger — and writing the seat's current world
forward into `LineDirection` every frame from the drive loop. One extra
property write per occupied chair per frame, only while someone is sitting.

### ✅ 🟠 Two of the four chairs sat you in backwards
The seat was built as `CFrame.new(position)` with no rotation, so it always
faced world -Z however the chair was turned. Measured: chair 1 mesh yaw 3.9 deg
against seat yaw -176.1, chair 4 mesh -180 against seat 0.

Reading a yaw off `CHR_Seat` would only work if the mesh had no baked rotation,
and these meshes do — the same trap the SurfaceGui face search exists for. So
forward is taken from geometry instead: the direction from the backrest to the
seat, flattened. A backrest is behind you in every chair ever made, and
geometry cannot have a baked rotation. All four now read `facing dot = 1.000`.

### Measured, final state
```
4 chairs rigged, all RelativeTo=World, all facing dot 1.000

  W           18.00 studs/s    dot with forward +1.000    upY 1.000
  S           17.92 studs/s    dot with forward -1.000    upY 1.000
  W half       9.00 studs/s    dot with forward +1.000    upY 1.000
  D turns right, A turns left

  worst upY across the ENTIRE test (drive, reverse, spin, curve): 1.0000
  stood up: 13 parts, 13 anchored, upY 1.000
```

It never tipped once. `ThrottleFloat`/`SteerFloat` rather than
`Throttle`/`Steer` so a gamepad stick gives a gentle nudge instead of full tilt;
identical on a keyboard.

### Not verified, and it needs a person
Every test above used a **dummy humanoid seated by the server**, so the server
also owned the physics. With a real player, network ownership of the assembly
moves to that player's client. The design accounts for it — constraint
properties replicate and the client honours them — but the input path
(client WASD -> `ThrottleFloat` -> server -> constraint -> client physics) is
about one round trip of lag, and nobody has felt it yet. **Sit in one and
drive it.** If it feels sluggish the fix is to move the drive loop into a
LocalScript for the occupant, which is a contained change.

Also untested: shoving a chair through a desk with a player in it, and what
happens if you drive one into the jail or off the map edge. One chair was
destroyed during testing by driving it somewhere it fell past the kill plane —
that was playtest-only state and the saved place still has all four, but it
suggests a chair driven off the floor is gone until the server restarts.

---

## Every world screen was distorted — 2026-09-27 (lane C: the actual root cause)

Andrew, on a second screenshot after the ticker resize: *"My guy... why is
this happening."* The type was still a thin smear in a fat black bar.

### ✅ 🔴 `SizingMode` was never set, so `PixelsPerStud` did nothing, anywhere

A `SurfaceGui` defaults to **`SizingMode = FixedSize` with `CanvasSize`
800x600**, and in that mode **`PixelsPerStud` is ignored entirely**. None of the
four places in this codebase that build a SurfaceGui ever set `SizingMode`. So
every world screen in the game has been stretching one 800x600 canvas onto a
face of a completely different shape:

| surface | face (studs) | PPS it set | squash |
|---|---|---|---|
| `TKR_Face` | 19.40 x 2.02 | 70 | **7.22x** |
| `BUL_Plaque` | 1.90 x 0.38 | 220 | 3.75x |
| `QTA_Screen` | 11.66 x 3.34 | 42 | 2.62x |
| `CSH_Display` | 0.85 x 0.31 | 320 | 2.08x |
| `BBH_StreakFace` | 5.60 x 2.60 | 48 | 1.62x |
| `TV_Screen` | 9.56 x 5.28 | 44 | 1.36x |
| `CRT_Screen` | 2.16 x 1.46 | 40 | 1.11x |

On the ticker one canvas pixel was 0.024 studs wide and 0.0034 studs tall. The
type was not small — it was **flat, by a factor of 7.2**. "Smushed" was the
literally correct word for it.

This is why the previous two passes barely moved the needle. Taller boxes did
nothing because the text was width-limited; wider cells helped a little, and
both were treating a symptom. Fixed by setting
`SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud` at all four build sites.

**Measured, ticker, at 30 studs:**

```
before   em 100 canvas px = 0.336 studs = 17% of the band, ink 12%  ->   6.3 screen px
after    em  94-96 px     = 93-95% of the band,            ink 65-67% -> 35-36 screen px
```

**5.7x.** And uniform: every field on the board lands on em 94-96.

### ✅ 🟠 The ticker was a green blob — and the stroke I added was the cause
Andrew, on the board once the type was finally big: *"one color and too bold
and minimal separation between characters making it look like a blob."* All
three complaints, one root cause and one side order.

**Too bold, and no separation between characters — the UIStroke.**
The proportional stroke rule (8% of glyph, clamped) was written while every
surface was still squashed 7.2x, when the type genuinely was hairline. Once the
distortion was fixed the glyphs went from 6 screen px of ink to 36, and the same
rule put a **6px stroke on a 96px glyph**. A UIStroke draws OUTWARD on every
side, so each character grew 6px in all directions and merged into its
neighbours. That is the blob, and it was self-inflicted.

Replaced with a **constant 1.0 canvas px**, which is self-regulating in a way
the proportional rule was trying and failing to be:

```
em  18-20 px (quota header, 8-9 screen px)   1.0px = 5.0-5.6%   a real lift
em  28-52 px (TV)                            1.0px = 1.9-3.6%   some help
em  96 px    (ticker, 36 screen px)          1.0px = 1.0%       invisible
```

Small text gets helped, big text is left alone, and nothing has to predict how
large the glyph will end up. **That deleted the entire solving apparatus** — the
box arithmetic, `surfacePx`/`boxPx`/`glyphSize`, the nine `SIZER_*` worst-case
strings, the deferred font-load pass and its `GetTextBoundsAsync` probe, and the
`TextService` dependency. A stroke that does not depend on glyph size cannot be
measured wrong, which also retires the `GetTextSize`-during-startup trap from
this file entirely. ~120 lines gone.

**Minimal separation — the font.** All three ticker fields are `Enum.Font.Code`
now, not GothamBlack. Measured at TextSize 100:

```
                 space   "IIIII"  "MMMMM"   "STONK"
  GothamBlack      25      145      395       307
  Code             48      240      240       240
```

Code's word space is double, and being monospace every character has the same
advance, so nothing crowds its neighbour. It is lighter than Black, which is the
other half of "too bold", and **narrower** — "STONK" is 240 against 307 — so the
type renders *bigger* in the same cell rather than smaller. Field widths
re-proportioned to the Code worst cases (240 / 336 / 408); all three still land
on em 96 in a 100.8px band.

**One colour — the symbol was green.** It was painted `Config.ASSETS[i].color`,
and those are world-prop colours: STONK is rgb(46,204,64), literally green, and
BNN, DOGZ and BTC read red or orange. On a board where green means up and red
means down, the symbol was shouting the same two words as the arrow beside it —
a STONK cell rendered green-white-green. DESIGN_SYSTEM is explicit: *"Never use
green or red decoratively — on a trading floor those two colours are
information."*

Symbols are now amber, DESIGN_SYSTEM's screen accent rgb(245,179,1), which is
what real trading boards letter symbols in and collides with nothing. Three
meanings, three colours: **amber names it, white prices it, green/red says which
way it went.**

Per-asset colour on the ticker wants the `uiColor` field on `Config.ASSETS` that
is already logged as needed — chosen for type rather than for props. Config
belongs to another lane, so that stays open.

**Measured after, every ticker field:**
```
font Code | em 96 | ink 36.2 screen px at 30 studs | stroke 1.00 = 1.0% of glyph
amber (245,179,1) symbol · white (246,250,255) price · green (60,240,90) / red (255,72,64) change
```
Sweep across all seven world surfaces: 0 with TextScaled off, strokes ranging
1.0% of glyph on the ticker to 5.6% on the quota board's smallest line.

**And it is the cheapest the ticker has ever been**: 41.2 writes per changed
string, against 52.2 for the pre-fatten control. Monospace is why — Code's
uniform advance means `TextBounds.X` barely moves when a digit changes, so the
TextScaled re-solve fans out into fewer derived property writes than a
proportional face does.

| build | writes / changed string |
|---|---|
| pre-fatten control | 52.2 |
| after the cell resize | 45.2 |
| after the SizingMode fix | 46.5 |
| **monospace + constant stroke** | **41.2** |


### ✅ 🟠 TextScaled has a hard ceiling of TextSize 100
Found while picking the ticker's new PPS, and it constrains any future surface.
Verified directly: a label in a 1200x500 box renders "BTC" at exactly 100, and a
`UITextSizeConstraint` with `MaxTextSize` of 200 or 400 **does not raise it**.

So **a canvas taller than ~143px can never hold text that fills it.** The ticker
band is 2.016 studs; at PPS 70 that is a 141px canvas and the cap alone would
have held the type to 71% of the band before cap-height was accounted for. PPS
is now **50**, giving a 101px canvas where the cap and the band coincide. Still
1.86x oversampled against the ~27 screen px/stud a player gets at 30 studs.

### PPS is now chosen per surface, for its viewing distance
It was never a real number before, so every value was arbitrary. Each is now set
so the canvas is modestly oversampled at the distance the thing is actually read
from, and verified:

| surface | PPS | canvas | res | needed | over |
|---|---|---|---|---|---|
| `TKR_Face` | 70 -> **50** | 970 x 100 | 50 | 27 | 1.86x |
| `CRT_Screen` | 40 -> **150** | 324 x 219 | 150 | 135 | 1.11x |
| `BBH_StreakFace` | 48 -> **90** | 504 x 233 | 90 | 81 | 1.11x |
| `BS_Paper` | 110 -> **220** | — | 220 | ~270 | — |
| `QTA_Screen` | 42 | 489 x 140 | 42 | 27 | 1.56x |
| `TV_Screen` | 44 | 420 x 232 | 44 | 27 | 1.63x |
| `CSH_Display` | 320 | 273 x 98 | 320 | 269 | 1.19x |
| `BUL_Plaque` | 220 | 418 x 83 | 220 | 202 | 1.09x |

`CRT_Screen` needed the biggest rethink: switching it to PixelsPerStud at its
nominal 40 would have made it genuinely 86x58 and visibly blocky at a desk — a
nine-fold resolution drop dressed up as a bug fix. Every canvas is nonetheless
smaller than the 800x600 it was actually paying for, so texture cost went down
across the board.

### ✅ 🔴 Two more labels were rendering at TextSize 8
`Interact.client.luau`'s `label()` helper set `TextScaled = true` and then
`TextWrapped = false` on the next line — **the same trap as the quota board's
DAY counter**, silently clearing TextScaled for every label it has ever built.
Only visible once the surfaces stopped being distorted:

```
BUL_Plaque   "TIMES RUBBED  0"    5.1 -> 34.7 screen px
CSH_Display  "$0"                 4.7 -> 57.7 screen px
```

Third instance of this trap in the codebase. You cannot have TextScaled and no
wrapping — they are the same switch. If you are about to type `TextWrapped`, put
it BEFORE `TextScaled` or not at all.

### Everything else that moved, measured at its own viewing distance
```
ticker           6.3 -> 36.2 screen px     cash display   4.7 -> 57.7
bull plaque      5.1 -> 34.7               streak "0"          -> 62.8
TV crawl         6.7 -> 16.3               TV headline         -> 22.3
quota DAY       16.2 (unchanged)           CRT desk screens    -> 17.6 at 6 studs
```
Final sweep: **0 distorted surfaces, 0 labels with TextScaled off.**

Perf unchanged: 46.5 writes per changed string against 52.2 for the pre-fatten
control — still the improvement the resize brought, no regression.

---

### ⚠️ CORRECTION: "AbsoluteSize is a lie in headless Studio" was wrong
The wall-boards entry below claims that world SurfaceGuis report a flat 800x600
`AbsoluteSize` because headless Studio never runs a render pass, and tells you
to derive the surface from `part.Size * PixelsPerStud` as a workaround.

**The observation was right and the explanation was wrong.** 800x600 was not a
placeholder — it was the real `CanvasSize`, because `SizingMode` was `FixedSize`.
Every surface genuinely was 800x600. Writing that off as a tooling artefact is
what hid the root cause through two rounds of changes, and it is why the first
two attempts at Andrew's complaint only nibbled at it.

The lesson is not about `AbsoluteSize`. It is: **when a measurement disagrees
with the model, do not reach for "the tool is lying" before checking the
property that would explain it.** `SizingMode` was one read away the whole time.

`part.Size * PixelsPerStud` is still what the fatten code uses, but now because
it is exact at build time, not as a workaround — and it is now the same number
`AbsoluteSize` reports.

### Still open on these boards
- **The quota board is the weakest surface now**: its header and regime line sit
  at 8-9 screen px and the quota/bank values at 11. The board allots small
  fractions of its height to five stacked rows, so the fix is a layout pass on
  that board, not a sizing one.

---

## The wall boards — 2026-09-27 (lane C: the fatten pass)

Every label on the ticker, the quota board and the news TV now carries a
stroke, and the thickness is computed rather than typed in. Three real bugs
fell out of measuring it, one of which had been hiding in plain sight.

### ✅ 🔴 The day counter had been rendering at 8px
`src/client/WallDisplays.client.luau`, quota board. There was a
`day.TextWrapped = false` with a comment saying TextScaled turns wrapping on
and that split "DAY 1" across two lines.

Setting `TextWrapped = false` AFTER `TextScaled = true` silently clears
TextScaled — Roblox treats the pair as coupled, and this place's default
`TextSize` is 8. **This is the exact gotcha already written down in this file's
own project notes, and it was live on the board the whole time.** Measured:

```
before   text="DAY 1"  TextScaled=false  TextSize=8   ->  5.1 screen px at 30 studs
after    text="DAY 1"  TextScaled=true   size 36      -> 23.1 screen px
```

4.5x, on the single most important number on that board.

The wrap it was guarding against does not happen. Solved against the real
113x36 box: "DAY 1" and "DAY 12" both fit on one line at size 36, which is the
full height of the box. Deleting the line was the whole fix.

### ✅ 🟠 The ticker type was short because the CELLS were narrow, not because the boxes were
Andrew, from a screenshot: *"the size is good it is just so smushed, make the
height of the text go from top to bottom."*

The label boxes were already 0.70–0.72 of the band, so they were not the limit.
**TextScaled fits text to whichever of width and height runs out first**, and a
ticker cell is enormously wider than it is tall, so every string hit the WIDTH
wall long before it used the band's height. The leftover height showed up as a
thin line of type floating in a fat black bar. Making the boxes taller on their
own would have changed nothing — the text was never height-limited.

The only lever is cell WIDTH, which means fewer assets on screen. That is
arithmetic, not a bug, and it is the same trade the older "ticker text is small
at a distance" entry identified as the open option.

Measured on the real 1358x141 surface. Worst-case width at TextSize 100 is 307
for the widest ticker, 336 for a 7-character price, 395 for `▼ 99.99%`.

| | cell px | glyph | ink as % of band | on screen @30 studs | assets/segment |
|---|---|---|---|---|---|
| before | 760 | 71–101, uneven | 35–50% | ~19–25px | 1.79 |
| after | 1547 | **134–135, uniform** | **67%** | **36.3px** | 0.88 |

Three changes, all in `WallDisplays`:
- `CELL_FRAC` 0.56 -> **1.14**, which is what actually buys the height.
- Field widths re-proportioned to each field's own worst-case string
  (27.3 / 29.1 / 34.5) instead of a flat 24 / 32 / 34, and heights 0.70–0.72 ->
  0.96. This is what makes all three land on the SAME glyph size: before, a
  short ticker like BTC rendered at 101px beside STONK at 59px in an identical
  box.
- `SCROLL_SPEED` 0.055 -> **0.09**. Tied to CELL_FRAC: an asset is twice as
  wide, so at the old speed a full pass would have taken 207s against a 300s
  trading day. Now 127s, against 102s before.

Verified live, every field on the board: all ten ticker ids solve to 135, prices
to 7 characters 134–135, `▼ 99.99%` 135. Degrades gracefully past that — an
8-character price is 117, a 999% move 118. Clip check: ink 94px plus 6px of
stroke either side is 106px inside a 141px band, so nothing touches the edges.

**Cost: the wall shows 4.4 assets at once instead of 8.9.** Five segments, so
five assets visible, and the scroll brings the rest round in 127s. If that is
the wrong trade the dials are in the CELL_FRAC comment: 0.85-of-band height
gives CELL_FRAC 1.01 (0.99 per segment), and dropping the % to keep only the
arrow gives 0.76 (1.31 per segment).

**It is also slightly cheaper.** Writes per changed string fell from 52.2 to
45.2 (station B, 3 x 5s). Expected in hindsight: with the glyph now limited by
the band rather than by the string, a price change no longer alters the fitted
text size, so the TextScaled re-solve fans out into fewer derived properties
than it did when every tick resized the type.

### ✅ 🟠 Every stroke on these boards was sub-pixel, and inconsistent
The thickness was a number typed at the call site — 2.5 on the ticker, 2 on
three quota labels, nothing anywhere else. At a 30-stud viewing distance
(1393x841, FOV 55, so 26.93 screen px per stud):

| surface | stroke | glyph | as % of glyph | on screen |
|---|---|---|---|---|
| ticker | 2.5px | 71–101px | 2.5–3.5% | **0.96 px** |
| quota (3 labels) | 2.0px | 23px | 8.0% | **1.28 px** |
| quota header / status / regime | 0 | — | 0% | 0 |
| TV, every label | 0 | — | 0% | 0 |

Two problems. A sub-pixel stroke is antialiased into a faint grey wash rather
than read as weight — which is what "coloured blur rather than numbers" in the
older entry actually is. And one typed number cannot mean the same thing on
three boards with three different PixelsPerStud (70 / 42 / 44) and very
different glyph sizes: the same 2.5 was 3% on one surface and would have been
11% on another.

So thickness is now **8% of the glyph's own height**, clamped to [1.5, 6.0]px.
The ratio is the one the quota board was already using and which reads; the
ticker was the surface that was too thin. The lower clamp stops a stroke going
sub-pixel; the upper one stops the outline closing the counters of e, a and 8
on GothamBlack, which is heavy before you add anything to it. Result:

```
ticker   glyph  71–101  stroke 4.96–6.00  (1.91–2.31 screen px)   was 0.96
quota    glyph  18–36   stroke 1.50–2.72  (0.96–1.74 screen px)   was 0–1.28
TV       glyph  11–28   stroke 1.50–2.24  (0.92–1.37 screen px)   was 0
```

**313 labels across all five ticker segments, the quota board and the TV. Zero
without a stroke. Zero below 0.9 screen px.**

The glyph size is solved from the part geometry, not from `AbsoluteSize` — see
the headless note below. Thickness is sized against the WIDEST string each
field will ever show (`SIZER_*` constants), because TextScaled shrinks the
glyph as the string grows, so the worst case gives the thinnest correct stroke
and the label can never blob when a longer value arrives.

### ✅ 🔴 `GetTextSize` silently returns fallback metrics during startup
This is the one worth remembering. It would have shipped, and it is a trap for
anything in this codebase that measures text at load.

`TextService:GetTextSize` does not yield or warn when the font it is asked
about has not finished loading. It answers with **fallback font metrics**. The
boards are built during startup, which is precisely when the fonts have not
arrived. Measured, width of `"88888.88"` at size 100:

```
Enum.Font.Code          at build 325      loaded 384      -18%
Enum.Font.GothamBlack   at build 354      loaded 395      -11%
```

A narrower measurement means a bigger glyph is believed to fit, so every stroke
solved at build came out 11–18% too thick, and two of the three ticker fields
were pushed into the STROKE_MAX clamp. Caught only because the live thicknesses
(6.00 / 5.84) did not match what the same function returned when re-run by hand
a minute later (4.96 / 5.20).

Fixed by deferring: each label gets its build-time estimate immediately, is
queued, and one task waits for the fonts and re-solves the lot. Waiting is done
two ways because neither alone is trustworthy — `GetTextBoundsAsync` to *ask*
for the font and yield while it loads, then polling a probe width until it stops
moving, because "the async call returned" and "the sync API now reports loaded
metrics" are not guaranteed to be the same instant. Converges in one poll in
practice. Verified: live thicknesses now match the loaded-font solve exactly.

### ✅ 🟡 The quota board's regime slot was built and never filled
A `regime` TextLabel has existed in the top-right of the quota board since the
board did, and nothing ever assigned it any text. It claimed a corner of the
board and said nothing. It now shows the market model's named trend phase from
`MarketStore.marketPhase()` — measured live reading `SELL-OFF`, `EXPANSION`,
`CHOP`. Costs one read; an unchanged string assignment is dropped by the engine,
so it adds nothing to the board's write budget except on the tick the phase
turns.

### ✅ 🟡 The broadcast cut-away joined the pass
`src/client/UI/Broadcast.luau` draws the TV's cut-away onto the same surface and
had no strokes at all — a lower third rendering hairline next to a stroked
ticker reads as two different screens. WallDisplays now sweeps the whole TV
subtree after building the cut-away and fattens anything without a stroke,
rather than listing Broadcast's labels, because Broadcast builds a different set
of them depending on whether the set model replicated. The two labels with
dynamic text carry their worst case as a `Sizer` attribute, set next to the
label in the file that knows what goes in it.

---

### ⚠️ CORRECTION to the writes/sec numbers in the entry above this one
**Raw writes/sec is not comparable between sessions, and the previous entry's
table treats it as if it is.** The metric counts GuiObject property changes, the
engine drops an assignment whose value is identical, and therefore the number
tracks *how much the market happened to be moving* far more than it tracks the
code. Same build, two sessions, same camera station: 1784/sec and 3761/sec.

The earlier control-vs-new table (2035 vs 1908, 1923 vs 1784) was measured with
the two builds in **different playtests**, so those gaps are market churn, not
the change. The conclusion it drew — no regression — still holds, but it was not
actually established by those numbers.

**The volatility-independent metric is writes per changed string**: writes/sec
divided by how many of the ticker's own formatted strings differ from the
previous 4 Hz rebuild. Measured over 5 x 5s windows at station B, both builds:

| build | writes/sec | changed strings/sec | **writes / changed string** |
|---|---|---|---|
| control, pre-fatten (stroke 2.50) | 3820 | 73.1 | **52.2** |
| the fatten pass | 3761 | 71.2 | **52.8** |

Window-to-window spread inside a session is about ±2%, so 52.2 vs 52.8 is
identical. **The fatten pass costs nothing** — expected, since UIStroke is not a
GuiObject and never enters this count, the solve runs once at build, and the
ticker's per-paint write pattern is untouched.

Use `writes / changed string` for any future comparison. Quote raw writes/sec
only alongside the changed-strings figure from the same window.

### 🟠 The TV crawl is 6.7 screen px and that is a layout problem, not a stroke one
Measured: the crawl label solves to an 11px glyph, **6.7 screen px at 30 studs**
— roughly half the legibility floor, and by far the worst readout on any board.
It is stroked now (at the 1.5 floor) but that does not help text that small.

The cause is that `tvCrawl` concatenates two headlines plus separators into a
box one lower-band wide, and TextScaled shrinks until the whole thing fits. Not
fixed here because the honest fixes both change behaviour and I could not see
the result:
- **one headline per pass instead of two** — glyph 11 -> ~19 (6.7 -> 11.6 screen
  px), no structural change, but halves the TV's information rate;
- **TextScaled off, fixed TextSize, let it overflow and be clipped by the band**
  — which is what a real crawl does, but the scroll maths
  (`0.18 - (scroll * 1.6) % 1.6`) is tied to the frame being exactly 2x wide,
  and a fixed-size string of unknown length will not wrap around cleanly.

Andrew's call. The second one is right if the crawl is meant to be read.

### Notes for the next person measuring text on a world surface
- **`AbsoluteSize` is a lie in headless Studio.** A SurfaceGui only resolves it
  after a render pass, and there is never one here (see the RenderStepped note
  in the entry above) — every world SurfaceGui in this place reports a flat
  800x600 regardless of its real size. Both boards reported 800x600 while being
  1358x141 and 490x140. Derive the surface from `part.Size` on the SurfaceGui's
  face times `PixelsPerStud` instead; that is the number the engine arrives at,
  with or without a frame drawn. An early pass of this work computed glyph sizes
  against the 800x600 fiction before that was spotted.
- **A one-call TextScaled solver is accurate enough.** Text width is linear in
  size, so one `GetTextSize` at a reference size gives the width-limited size by
  proportion; take the smaller of that and the box height. Checked against an
  exhaustive search over fourteen real strings from these boards — never off by
  more than 1px. Only genuinely wrapping text (the TV headline and crawl) needs
  the height re-checked against the wrap constraint and bisected.

---

## The readout layer — 2026-09-27 (lane C: one market store)

Four surfaces read the market and all four implemented the intake privately.
That is now one module, `src/client/UI/MarketStore.luau`, and there are **zero
MarketInit / MarketTick handlers left anywhere else on the client**.

### ✅ 🔴 The four desk monitors were dead for whole sessions
`src/client/TerminalUI.client.luau`. `ready` was set **only** by `MarketInit` —
a one-shot fired from `Players.PlayerAdded`, which regularly lands before a
LocalScript in StarterPlayerScripts has connected. Lose that race and the
`MarketTick` handler returned at its first line forever. Not intermittent
within a session: dead for the whole session. The file even carried a comment
saying MarketInit fires from PlayerAdded and lands before the client is ready,
sitting directly above the guard that assumed it had not.

The same race had already been found and patched three times in three other
files. The fix is not a fourth patch, it is deleting the reason there is
anything to patch.

**The rule, now in one place:** bootstrap from the CONTINUOUS stream, treat the
one-shot as enrichment. `MarketTick` arrives at `MARKET_BROADCAST_HZ` forever
and cannot be missed, so prices and `ready` come from it. Static per-asset
metadata comes from `Config.ASSETS`, which is code and cannot race at all.
`MarketInit` is then pure bonus — it is the only carrier of candle *history*, so
a missed one costs the chart its past and nothing else.

**Measured deterministically, not by luck.** The MCP executor's `require()`
returns a fresh module table, and the join one-shot had fired long before, so
requiring a clone of the store mid-session produces an instance that can *only*
ever see the tick stream — a clean room with `MarketInit` guaranteed absent.
That instance:

```
readyAfter=0.06s   hasHistory=false (as expected)   prices[1]=772.51
candlesBuilt=30 in 12s (3 per asset at CANDLE_SECONDS=3 — exactly right)
working[1]=o=771.08 h=775.43 l=768.84 c=772.51   change[1]=+0.74%
```

**And integrated, over ten cold starts in a row** (the race is a coin flip, so
one success proves nothing): `monitorsDrawing=4/4` on every single one, with
real symbols and prices on all four screens and 48 live candle frames each
(24 bodies + 24 wicks). Runs 1–10, no exceptions.

Belt and braces on the server too: `Market:sendInit` now fires the payload a
second time at +4s (`INIT_RETRY_DELAY`), rebuilt rather than reused so it does
not hand the client a four-second gap. One extra packet per join, not per tick.
The store replaces history rather than appending, so a doubled payload is inert.

### ✅ 🟠 The wall ticker and the overlay terminal disagreed about "%"
`TradingTerminal` rebased `opens` to the live price at the opening bell, so its
rail showed the day's move — the number reference frame 05 shows. `WallDisplays`
never rebased anything, so the wall ticker showed the move since whenever that
client first heard a price. Same glyph, two different numbers, on two surfaces
you can see at the same time.

The store rebases once, at the bell, and both read it. Measured after ringing
the bell — store `changePct` against the ticker's own painted cells:

```
BTC  -0.87% / ▼0.63    GOLD +1.90% / ▲2.15    OIL  +1.15% / ▲1.02
BNN  -2.11% / ▼2.26    STONK -0.87% / ▼1.00   AERO -3.04% / ▼3.08
DOGZ +0.91% / ▲1.14    MOON +4.98% / ▲5.28    VOLT +6.38% / ▲6.60
BRIK +2.83% / ▲2.61
```

Sign agrees on all ten; the residual is the ≤250ms between the board's 4 Hz
repaint and the read. Before this, those cells read 5–15%.

### ✅ 🟡 Three candle clocks became one
`TerminalUI` and `TradingTerminal` each ran their own `candleClock` off
Heartbeat, started whenever that script happened to load, so the desk monitor
and the overlay closed the same bar at two different moments. One clock now,
one Heartbeat connection, and it reads `candleSeconds` from the init payload
rather than assuming the config value.

### ✅ 🟡 Two more duplications collapsed on the way
- **Ticker ink** (asset colours lifted to a readable luminance, because OIL's
  prop grey `(70,70,76)` is invisible as type on navy) was written out in
  `TerminalUI` and again in `Terminal.luau`. It is `MarketStore.ink[i]` now,
  computed once at load.
- **Price precision from `tickSize`** was computed in `TerminalUI`; it is
  `MarketStore.format[i]` now.
- The phone kept its own `prices`; it reads the store's. It keeps `series`,
  which is a sparkline downsample and genuinely presentation.
- Client memory went *down*: `TerminalUI` kept 72 candles per asset and
  `TradingTerminal` kept 300 of the same bars side by side. One list at 300.

### Writes/sec — measured, and A/B'd against the old code
The rule in `WallDisplays`'s header is that this must not get slower, so it was
measured instead of eyeballed: every `GuiObject` under every world SurfaceGui
(672 of them) had `.Changed` counted for 5s at three fixed camera stations, on
the new build and then on a control build of `WallDisplays` with the private
intake put back and nothing else changed.

| station | control (old intake) | new (store) |
|---|---|---|
| A — desk seat, eye (20, 4.82, −7.37) → (20, 4.82, −13.37) | 2035 /s | **1908 /s** |
| B — floor centre, eye (0, 8, −20) → (0, 10.4, −47), all 5 tickers | 1923 /s | **1784 /s** |
| C — corner oblique, eye (40, 8, −24) → (54, 6.7, −20) | 345 /s | **349 /s** |

Slightly *lower* at A and B, noise at C. No regression.

Note for whoever measures next: these numbers are **higher than the 327–1,451
recorded in the previous pass**, and that is the camera position, not a
regression — which is exactly why the control column exists. Stations A and B
both have all five ticker boards dead-on and facing; the old range was clearly
sampled somewhere less demanding. Use the three stations above so the next
comparison is like-for-like.

### Legibility — measured live, nothing under 14px
Every visible `TextLabel` / `TextButton` / `TextBox`, `TextBounds.Y` read live
at a **1393×841** viewport:

| ScreenGui | labels | min | under 14px |
|---|---|---|---|
| BrokeStreetHUD | 9 | 16.0px | 0 |
| BrokeStreetOverlay (alerts, phone) | 47 | 14.0px | 0 |
| TradingTerminal | 68 | 14.0px | 0 |
| BrokeStreetMenu | 135 | 14.0px | 0 |

Desk monitors read `BNN` / `84.26` / `-8.53%` at 78px and 60px in SurfaceGui
space (86px-wide surface, PixelsPerStud 40) — a separate scale from the
overlay's 14px floor, and not compared to it.

### 🟠 RenderStepped never fires in this Studio — and that explains `screen_capture`
Verified directly: an injected LocalScript counted `heartbeat=181
renderstepped=0` over 3 seconds. The viewport is not rendering when Studio is
driven through the MCP, which is why `screen_capture` times out "essentially
always" rather than intermittently — there is no frame to capture.

Consequences for anyone verifying client UI here:
- **Probe on `Heartbeat`, never `RenderStepped`.** A `RenderStepped:Wait()` in a
  probe hangs forever and reads as a broken script.
- The game itself is unaffected: `TerminalUI`, `WallDisplays`,
  `TradingTerminal` and `HUD` all draw from `Heartbeat`.
- `SurfaceGui.MaxDistance` render-culling is invisible to measurement here, so
  what you are counting is script work, which is the thing that matters anyway.

Also worth knowing, and contrary to the note in the lane-C handoff: an
**injected LocalScript can `require()` the real module instance** at
`Players.LocalPlayer.PlayerScripts.Client.UI.<name>` and gets the same cached
table the game is using. The fresh-VM problem belongs to the MCP executor's own
`require`, not to the probe's. You still need the StringValue to get the result
back out.

### Not done in this lane
- **`NEAR_CANDLES` is still capped at 24** and should stay there — 86 pixels
  across 30 slots is a 1.8px body. The overlay is where you read a full chart.
- **`WallDisplays.fatten()`** (the UIStroke that stops LED glyphs rendering
  hairline) is untouched and still used only where it already was.
- The comment in `TerminalUI` claiming `CHART_VISIBLE_CANDLES` is 30 was stale —
  it is 100. Corrected.

---

## From Andrew's first real playtest — 2026-09-27

She asked for these to be recorded, not fixed yet; the immediate focus is the
trading terminal and the market simulation. Ordered roughly by how much they
hurt.

### 🔴 The desk phone does the wrong thing entirely
`PHN_DeskPhone`, `Services/Interactables.luau`
Built as "slam the phone" — a rage interaction. She likes the feel but that is
**not what the phone is for**. It should be an **incoming-call channel**: someone
rings, and you get **a card with several response options** (cold-callers, tips,
the shady guy, a boiler-room pitch). Style it like the `SHADY GUY` card in
`reference/frames/15_desk_corner_shadyguy_card.png` — dark translucent rounded
panel anchored in the world, bold gold/cream letter-spaced caps header. Note the
frame only shows the header; the option rows are hidden behind the video overlay,
so the option list is ours to design. Keep the slam as a minor extra if it fits.

### 🟠 The phone should be a GTA-style peeking phone, not a "FEED P" label
Currently the phone is advertised by a text hint reading `FEED  P`, which is a
keybind caption pretending to be UI.

What it should be (Andrew, 2026-09-27): **the top ~10% of the phone sits
poking up from the bottom-right corner of the screen at all times**, like GTA.
You either press `P` or click the visible sliver, and the phone slides up into
view. Closing slides it back down so only the sliver shows.

Why it is better: the phone becomes a physical object you glance at rather than
a hotkey you have to remember, the sliver is a persistent affordance that needs
no tutorial, and an unread-post indicator on the visible strip gives us a place
to signal "there is news" without a popup. It also matches the phone being a
real information channel (see the desk-phone entry above and
`reference/frames/07_PHONE_FEED_GUI.png`).

Touches `src/client/UI/Phone.luau` and the hint in `src/client/HUD.client.luau`.

### 🟠 Notifications are weak across the board
Her words: *"the whole notification system for the days needs to be better... and
overall, all the notifications really suck."* The day/round announcement is the
worst offender. She separately loves the **day/round structure itself** ("very,
very beautiful") — so this is presentation, not concept.

### 🟠 Wall LED tickers look bad and still do not fill the bar
`src/client/WallDisplays.client.luau`, `TKR_TickerStrip`
Related to the older "ticker text is small at a distance" entry but distinct:
the strip **does not fill its bar**, which was thought fixed and is not.

### 🟡 The loading screen and menu need real design work  *(first pass done)*
Deferred by her explicitly — *"that is more so a UI design kind of thing"* — but
flagged as needing "a lot of work". **A first pass landed 2026-09-27**:
`LoadingScreen.client.luau` and `UI/Menu.luau` were rebuilt onto a logical
canvas with fixed type sizes, Luckiest Guy / Oswald / RobotoMono, gold hairline
structure and a full-bleed layout. Her verdict: *"I like a bunch of this stuff
you did... the menu looks really good."* What is left from that pass is logged
as its own entries in the next section.

### 🟡 Vending machine does nothing  *(a dev product is proposed for it — MONETIZATION_PROPOSAL §2.3)*
`VM_VendingMachine`. Prompt exists; nothing happens.


**Proposed disposition: `docs/notes/MONETIZATION_PROPOSAL.md`** (2026-09-27).

### 🟡 The toilet newspaper is too thin
It prints live headlines, which is the right idea, but needs **much more
detail** on screen when you sit down.

### 🟡 "Rub the bull" is illegible
`BUL_BullStatue`. Her words: *"I don't know what that does, to be honest."*
Either give it a visible, readable payoff or cut it.

---

## Found during the terminal/market pass — 2026-09-27

### 🟠 The order ticket has no preview before you commit
`src/client/UI/Terminal.luau`. You press LONG/SHORT and BUY with no statement of
what you are actually about to do. The RSE2 reference
(`reference/competitors/RSE2.md`) shows an `ORDER PREVIEW` block — position
size, estimated quantity, estimated fill, fee, **liquidation price** — sitting
between the size controls and the commit button.

Liquidation price especially: at x100 the liquidation is roughly 0.9% away, and
the player currently has no way to see that before committing. This is the
single biggest gap the reference exposes.

### 🟡 Smaller gaps from the RSE2 reference
All detailed in `reference/competitors/RSE2.md`, in priority order: no
sparklines in the asset rail · thin metadata row (no mkt cap / 24h high-low /
volume / P/E / 52-day range) · no indicator legend chips with their own settings
and close buttons · no candle countdown on the price axis · locked-but-visible
treatment unused despite the shop and difficulty tiers being natural fits.

### 🟠 The in-world desk monitors look like a different game
`src/client/TerminalUI.client.luau` hardcodes its own greyscale palette and does
not read `Theme` at all. Now that the overlay terminal is navy/gold/white with
Oswald and RobotoMono, the four CRT screens on the desks visibly do not match it.
Fix is to route `TerminalUI` through `Theme.C` and `Theme.FACE` like everything
else.

### 🟡 The order panel is tight at 1366×768
`src/client/UI/Terminal.luau`. Nothing clips, but stake and leverage chips render
at ~10px on a small window. The honest fix is **fewer stake rungs**, which is a
design call rather than a layout one — `Config.STAKE_STEPS` currently has seven.

### 🟡 Asset colours are world-prop colours being used as UI ink
`Config.ASSETS[].color` was chosen for physical props. OIL's `(70,70,76)` is
effectively invisible in a navy ticker box. `Terminal.luau` works around this at
runtime with `tickerInk()`, which lifts any asset colour toward white until it
clears a luminance floor. That is a patch over a data problem: the assets want a
separate `uiColor` field.

### ⚪ MenuController runs two RenderStepped connections
`src/client/MenuController.client.luau`, one of them re-applying character
hiding every single frame. Not currently measurable against 14ms of headroom,
but it is the first place to look if lag is reported again.

### 🟡 Fourth toilet has no cubicle
`BTH_BathroomSet` — bowl at x=31.37, z=15.90.
Three toilets at z=44.73 each sit in a proper stall (three `BTH_StallPanel`,
three `BTH_StallDoor`). A fourth complete toilet sits against the *opposite*
(south) wall at z≈15.9 with no partition around it at all. It is inside the
bathroom, so it is not a stray in the open office — but it reads as an
accidental duplicate. Left in place deliberately: an open toilet is a plausible
spot for the newspaper interaction, so this is a decision, not a bug to
auto-fix. Either give it a stall or delete it.

### 🟠 Floor rendering glitch
`Workspace.BrokeStreet_Map.Shell.Floor`
Andrew reported a visual glitch in the floor. One cause was found and fixed —
the shop's red carpet sat at y=0.00, exactly coplanar with the floor's top face,
which z-fights. It is now at y=0.06. **If the glitch persists it is something
else.** Other candidates not yet ruled out:
- `Skyline.GroundHaze` is a 700x300 plane at y=-1 that may clip the floor edge
- the jail room floor at (220, 0) shares the same y-plane
- very large flat parts can shimmer at distance regardless of overlap
Next step: get a screenshot of where exactly it appears, then binary-search by
hiding the Skyline folder and the carpet in turn.

### ✅ Chairs collapse and cannot be driven  *(FIXED 2026-09-27 — see the chairs entry)*
`src/server/ChairService.server.luau`
Andrew sat in one and **the chair fell flat and WASD did nothing**. Both
halves were real and both are fixed. The upright constraint was holding the
seat's RIGHT vector to world up — pinning the chair on its side on purpose,
because `AlignOrientation.PrimaryAxis` does not mean what it reads like. And
there was no drive code at all: a VehicleSeat's MaxSpeed/Torque/TurnSpeed only
drive wheels, and this chair has none.

Now measured at 18.00 studs/s forward, -1.000 dot in reverse, 9.00 at half
throttle, D right and A left, and upY 1.000 through every test. Two things in
that entry still want a human: how the input lag feels with real network
ownership, and what happens when a chair is driven off the floor.

### 🟡 Screen capture times out intermittently
Roblox Studio MCP `screen_capture`
Fails with a timeout maybe one call in three, then works again. Studio itself
stays responsive (script execution is fine throughout). Worked around by
verifying via measurement instead, but it slows visual review.

### ✅ Ticker text is small at a distance  *(SOLVED 2026-09-27 — see the wall boards entry)*
`src/client/WallDisplays.client.luau`
The LED face was raised from 1.09 to 2.02 studs of a 2.52 housing and the type
got bigger, but from across the floor it still read as coloured blur rather than
numbers.

The guess recorded here was right: it was `CELL_FRAC`. TextScaled was
width-limited, so the type could never use the band's height no matter how tall
the boxes were — which is why raising the face and the boxes had not fixed it.
`CELL_FRAC` is 1.14 now, glyphs are 134–135px in a 141px band (ink 67% against
35–50%), and the cost is 4.4 assets on the wall at once instead of 8.9.

### 🟡 Bull statue head reads slightly rhino from some angles
`assets/blender/props/bull_statue.py`
Flagged by the agent that built it. The horns resolve it from most angles; it is
the 3/4 front where the muzzle looks long. 10 iterations already spent.

### 🟡 Cannot drive the terminal from tooling
Synthetic keyboard input and `ProximityPrompt:InputHoldBegin/End` do not trigger
`Triggered` from an MCP script context, so the terminal cannot be opened for
automated screenshots. It works from real input. Verification of UI changes is
done by measuring panel rects and ZIndex instead of by eye, which is arguably
better but means visual regressions need a human look.

### 🟠 Nobody has actually *looked* at the game
Every visual claim in `docs/notes/NIGHT_LOG.md` comes from measuring instance
rectangles and reading text back, because `screen_capture` timed out on every
attempt (see the entry above). The layouts were verified numerically — chart
larger than the order panel, 805 GuiObjects audited for overflow, zero real
overflows — but no human or tool has seen a single frame. **Walk the floor for
five minutes before trusting any of it.** Lane C specifically flags the
terminal's right column, which uses scale fractions and was only measured at one
window size; worth a look at a non-16:9 aspect.

### 🟠 Hover sound and music still missing
The old game's UI sounds are in (`Config.UI_SOUNDS`, played by
`src/client/UI/Sfx.luau`, all 11 verified to load in this place). Two gaps:
- **HOVER** — the one Andrew likes most. It lived in the old game's
  `ReplicatedStorage.Shared.Constants.Sounds` module, which was not in the
  exported `live-source`. The slot exists and is wired to every button; it only
  needs the id.
- **Music** — nothing plays. The old game's tracks are pet-game music and do
  not fit. Direction agreed 2026-09-27: menu = lounge funk / jazzy boom bap;
  trading = driving funk house with an intense stem for the last 60s. The
  MUSIC slider in Settings still reads nothing.

### 🟡 Leaderboard once opened on the wrong board
2026-09-27: the first open of LEADERBOARD in a session showed the lifetime
board under the SOLO tab. It happened while the profile was still retrying a
session lock from an aborted test; later opens and every tab click were
correct. Unconfirmed — watch for it.

### 🟠 Fortune events, the bull and desk calls — core built, set pieces not
`Fortune.luau` (10 firm-wide events, bull doubles the rate once per day) and
`DeskCalls.luau` (a random desk phone rings every 45-80s; the answerer gets a
card from 200 scripts in `PhoneCalls.luau`; the good/bad roll happens after
the choice). Tested in Studio: events land, the pitch path debits 4% of quota,
unanswered cards resolve as the walk-away option. A Studio-only
`ServerStorage.BS_Debug` BindableFunction drives services from the command bar.
NOT built: NPC set pieces (chip: "Build fortune-event NPC set pieces"), more
Wolf-of-Wall-Street events, and the card never shows on a 2nd player's screen
when someone else answers (by design, but nobody else knows a call happened).

### 🟡 Legibility pass measured, not eyeballed
2026-09-27: every menu, HUD and terminal label was measured in Studio at a
1393x841 window — minimums are now 14px (menu, terminal) and 16px (HUD), with
no text overflowing its box. It has NOT been looked at by a person yet. The
terminal's right column now runs full height beside a chart-width positions
table; check that reads well with 4 open positions.

### 🟡 News lane and chart lane from the cut-off session are unverified in play
The market rewrite was measured and retuned (see Fixed). The other two lanes
that were interrupted by the session limit left code behind — 246 headlines,
a whale telegraph that names its asset, SMA / OHLC / volume on the chart — and
it boots with no errors, but nobody has played a full day against it yet.

### 🟠 Sound is a first pass only
The elevator ding exists and four interactable sounds were upgraded to real
library audio. `docs/DESIGN_SYSTEM.md` §6 also specifies a two-note rise on a
profitable close, brass when quota is met, one long low note on collapse, and a
ticking that speeds up as Heat climbs. **None of those are built** — they want
composed audio rather than sound-library picks. Settings store `music` and `sfx`
volumes and nothing reads them, because there is no audio system to read them.

### ✅ 🟡 Cosmetics can be bought but not worn  *(FIXED 2026-09-28 — Services/Wardrobe.luau; see the top of this file)*
`Save.luau` buys, owns and syncs cosmetics, and `Config.COSMETICS` is the
catalogue — but nothing puts them on the character. The FLEX money gun works
because `Interactables:setOwnershipCheck` is deliberately left unwired, so
everyone currently owns everything. Wire that up at the same time as real
gamepasses, or the money gun stops being free the moment ownership is enforced.


**Proposed disposition: `docs/notes/MONETIZATION_PROPOSAL.md`** (2026-09-27).

### ✅ 🟡 Clean shop items are bought but do nothing  *(now LOCKED, client and server — see the shop entry at the top)*
`EXTRA_SLOT`, `INDICATORS`, `SECOND_MONITOR`, `BIG_STEPS`, `FAST_EXEC` and
`COFFEE` are purchasable, owned, and broadcast to the party — but nothing
consumes the inventory. Lane C deliberately did not guess: defaulting
`BIG_STEPS` to "unowned" would have locked stake steps that work today. Trade
and Terminal both need to read `Shop:has(...)`.


**Proposed disposition: `docs/notes/MONETIZATION_PROPOSAL.md`** (2026-09-27).

### ⚪ Bail has no button
`Heat:bail(payerName)` works and is priced from `Config.BAIL_BASE`, but no UI
calls it. Main accepts `{ action = "bail" }` on the trade remote; something in
the HUD needs to fire it while a teammate is in the cell.

---

## From Andrew's second playtest — 2026-09-27 (menu + loading pass)

She reviewed the rebuilt loading screen and menu and asked for all of this to
be **recorded, not fixed on the spot**. Ordered by how much it hurts.


**Proposed disposition: `docs/notes/MONETIZATION_PROPOSAL.md`** (2026-09-27).

### ✅ 🔴 The whole in-game HUD keeps drawing underneath the menu  *(FIXED — and this entry is STALE; see the top of this file)*
`src/client/HUD.client.luau:52`, `src/client/MenuController.client.luau:284`
This is the single biggest reason the menu *"doesn't strike me as a menu... it
looks like something's glitching."* It is not a styling problem.

`hudGui` is created once at DisplayOrder 5 and **nothing ever disables it**.
`enterMenu()` sets `inMenu` and calls `menu:setVisible(true)`, but never touches
the HUD. The menu is DisplayOrder 90 so it paints on top, yet the HUD is still
live underneath, and its bright gold-on-transparent type reads straight through
any scrim that is not fully opaque. In her screenshot the menu says `CASH $0`
top-right while the HUD says `$50,000` top-left, with `HEAT 0/100`, `LOBBY`,
`FEED` and a running day clock all visible through the menu at once.

`RUB THE BULL` is also visible: ProximityPrompt UI renders in its own layer and
ignores ScreenGui DisplayOrder entirely, so it has to be disabled, not covered.

Fix is small and mechanical: `enterMenu`/`exitMenu` toggle `hudGui.Enabled` and
the overlay GUI, and disable prompts the same way the terminal already does
(see the fixed entry "E did not close the terminal"). **Do this before touching
the scrim** — most of the glitchy feel goes with it.

### 🟠 The menu background reads as a transparency bug, not a surface
`src/client/UI/Menu.luau` — the `Scrim` frame in `Menu.new`
Her words: *"it just looks like a translucent text over the screen... if I were
to see this in a different game I would think the game's glitching."* Partly
caused by the HUD entry above, but the scrim itself gives the eye nothing to
read as a deliberate surface: no blur, no vignette, no panel behind the
content, so the type appears to float on the world.

Candidates, cheapest first: a `BlurEffect` in Lighting toggled with the menu
(this is the one that reads as "menu" immediately); a vignette image; a real
panel with a gold hairline behind the content column; a halftone texture over
the scrim — she has halftone assets and offered them.

### 🟠 Trading terminal has no mobile or interface-scale story
`src/client/UI/Terminal.luau`
Her explicit ask: at every interface-scale setting **and** on a phone, nothing
in the terminal may overlap, clip or fall off screen. It is the densest screen
in the game — chart, asset rail, leverage chips, stake stepper, order buttons,
positions table — and it has only ever been measured at one window size (see
"The order panel is tight at 1366×768").

The menu and loading screen now use a logical canvas: root sized to
`viewport / scale` with a `UIScale`, plus a wide/narrow layout flip. The
terminal should get the same treatment. **Left alone deliberately** — she asked
for the terminal to be held until the front end settled.

### 🟠 The HUD bar under QUOTA shows time, not quota
`src/client/UI/HUDPanel.luau:199` — `self.phaseFill`
The fill directly beneath the quota label is phase progress, i.e. the clock.
There is already a clock two labels to its left, so the bar spends the most
glanceable strip on the overlay repeating it. Her call, and it is the right
one: **it should show how close the party is to the quota.** Bank vs quota is
already on the panel, so this is a rewire, not new data.

### 🟠 SOLO skips the setup step
`src/client/UI/Menu.luau` (rail item), `src/client/MenuController.client.luau`
SOLO fires immediately and launches. She wants it to go through the same
configuration a lobby does — difficulty at minimum — and only then drop
straight into the run, with no waiting-for-players step. So: a small SOLO
screen reusing `difficultyPicker`, then launch.

### 🟠 The menu wordmark collides with Roblox's own topbar
`src/client/UI/Menu.luau` — `_buildTopBar`, and `Theme.screenGui` sets
`IgnoreGuiInset = true`
`BROKESTREET` sits at the very top-left, directly underneath Roblox's hamburger,
chat and microphone buttons. The loading screen already learned this — nothing
we draw in the top ~40 pixels is ours — but the menu's top bar starts at y=0.
Either inset the top bar or move the wordmark clear.

### 🟡 The CASH chip in the menu top bar is weak
`src/client/UI/Menu.luau` — `_buildTopBar`
Her word for it: *"it is mid."* A gold-outlined rounded rectangle with a tiny
caption top-left and the value bottom-right, and a lot of dead space between
them. It is the only persistent number on the menu and it should carry itself
better than a form field.

### 🟡 Cosmetic card borders are clipped at the scroll edges
`src/client/UI/Menu.luau` — `_buildShop`
The gold hairline on the top row and the left column is cut off. Classic
`ScrollingFrame` problem: a `UIStroke` flush against the canvas edge is clipped
by the scroll clip rect. Fix is a `UIPadding` of a few pixels on the scroller.

### 🟡 Cosmetics have no item art
`Config.COSMETICS`, `src/client/UI/Menu.luau` — `_buildShop`
All eight items are type only. She will supply image assets. Needs an `image`
field on each Config entry and an `ImageLabel` on the card, with the type
layout still working when the field is empty. She also wants the cards to
"look better" generally — worth doing in the same pass as the art, since the
art changes the layout.

### 🟡 The DAY 1 card's presentation
`src/client/UI/Alerts.luau`
*"I like the information on it. I just don't like how it's presented."* The
content is right — THE FIRM / DAY 1 / QUOTA / SHARED BANK / the instruction
line. The arrangement is not: everything is centred, the quota reads larger
than the day, there is an odd gap inside `QUOTA    $40,000`, and the
instruction line is small grey text at the bottom where it is easiest to miss.
Part of the existing "Notifications are weak across the board" entry, but this
is the specific one she looked at.

### ⚪ Leaderboard has no player avatars
`src/client/UI/Menu.luau` — `setLeaderboard`, `src/server/Services/Save.luau`
She asked whether storing faces is too hard. It is not, and nothing extra needs
storing: `Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot,
Enum.ThumbnailSize.Size100x100)` resolves from the userId alone. Save already
keys everything by userId. The call yields, so it has to be spawned per row and
cached rather than run inline during layout.

### ⚪ The name "Broke Street" may collide with an existing title
She likes the name and wants to keep the Wall Street pun, but believes there is
a Steam game with the same name and does not want the risk. Titles are not
copyrightable; the real exposure is trademark, and Roblox will act on a
complaint regardless of the merits. Not a legal opinion — but if it is going to
change, changing it now is far cheaper than after launch: the wordmark is a
two-part lockup (white half, gold half) in `Menu.luau` and
`LoadingScreen.client.luau`, plus `Config.PLACES` and the place name itself.

---

## The terminal text floor — 2026-09-27

### ✅ 🟠 The terminal shrank its own text below the legibility floor
`client/UI/Terminal.luau`. Measured with real data and two open positions at a
1393x841 window: **33 on-screen labels under the owner's hard floor of 14px** —
the price axis at 11, every metadata caption at 12, the asset name, the session
change and both position rows at 13.

**Root cause, and it is one line.** `_relayout` computes
`s = clamp(shellHeight / 800, 0.62, 1.35)` and multiplies every pixel constant by
it. The measured scale at that window was **0.690**. Every constant in this file
was chosen at the 800px reference — so a caption designed at 14px renders at 9,
and an 18px value box renders at 12. No font change can rescue any of it, because
the labels are `TextScaled` into boxes that are themselves 11-13px tall. **The box
is the problem.**

An earlier probe reported 0 under 14px and that was wrong: it called
`t:render({})` with an empty view, so the labels held `—` and the chart had no
axis. Labels only get too small once they have something to say. Any future audit
must run against a live run with positions open.

### The fix: `pxT`
A second scale helper that **never shrinks below the design size**:

```lua
local function pxT(n: number): number
    return math.max(math.floor(n * s + 0.5), n)
end
```

A pure proportional layout cannot honour an absolute text floor at every window
size; something has to give. What gives is **spacing, not legibility** — the
text-bearing strips keep their design height and the chart plot, which is
elastic, absorbs the difference. On a window at or above the 800px reference this
changes nothing at all.

Applied to the strips that are nothing but text: the metadata row, the OHLC
strip, the time and volume axes, the price and countdown badges, the chart ticker
badge, the header captions, the whole asset rail, and the positions band.

**Measured after, same conditions:**

| | before | after |
|---|---|---|
| BTC selected, 2 positions | 33 | **12** |
| NRML selected | 29 | **3** |

### What is left, and why it is a different kind of problem
Of the 12 remaining, **10 are width-limited, not height-limited** — the box is now
20-26px tall and the text still renders at 13 because the string does not fit
across the column:

```
"1000.42"        in a  45px OHLC cell
"+0.83 (+0.08%)" in an 85px OHLC cell
"3 S   C H G"    in a  43px tracked caption
"BTC   LONG  $10,000  x25 …" in a 263px position row
```

That is not a mechanical fix, it is a **column-design decision**, and it belongs
to whoever owns the terminal layout:

- The OHLC strip runs six cells (O H L C V CHG) across a chart that is 0.66 of
  the body. Either it carries fewer cells, or the values get shorter (drop to 2
  significant decimals on four-figure prices), or the strip wraps.
- The position row packs asset, side, margin, leverage and entry into one string.
  It wants to be columns, not a sentence.

The two genuinely height-limited leftovers are the `▲`/`▼` direction glyph in a
12x11 box (a glyph, not text — arguably fine) and the focus card's percentage.

### ⚠️ Method note for the next audit
```lua
-- inject into PlayerGui, with a REAL run and positions open:
local t = require(plr.PlayerScripts.Client.UI.Terminal).get()
t:setVisible(true); task.wait(2)
for _, d in ipairs(t.shell:GetDescendants()) do
    if d:IsA("TextLabel") and d.Visible and d.Text ~= "" and d.TextBounds.Y > 0
       and d.TextBounds.Y < 14 then ... end
end
```
Check ancestor visibility too, or hidden tabs inflate the count. A box taller than
~18px that still renders small is width-limited; anything else is the scale.

`Terminal.get()` was added this session for exactly this — the instance otherwise
lives inside `TradingTerminal.client`'s closure and no probe can reach it.
---

## The unlisted skin and the bugs — 2026-09-27

Owner, on the first build: *"make it so the bugs can be all over the screen (i see
none right now) and make the UI have a different background color overall only in
the suspicious ones."* Both fair — the bugs were logged as not built, and tinting
only the rail row was too subtle to register.

### ✅ Selecting an unlisted ticker repaints the WHOLE terminal
`client/UI/Terminal.luau`. Not just the row: the shell, every panel, every inset
and the chart well all move from navy to a green-black.

`C.BG (10,18,34)` → `(10,14,10)`, `C.PANEL` → `(19,26,17)`, `CHART_WELL` →
`(6,10,6)`, and the pinned focus card goes from gold to the sickly green, because
gold is the house colour and these are not the house.

**Collected by walking the shell once after build** and taking every frame
already painted one of those three colours, rather than by naming panels. That is
deliberate: this file builds dozens of insets and badges out of the same few
colours, a hand-written list would miss half of them on day one, and it would rot
the moment somebody adds a panel. 27 frames matched.

The chart well had to be added explicitly — it is a step darker than `C.BG` by
design ("a recessed screen inside a navy panel"), so the first version left a
navy chart sitting inside a green terminal, which reads as a rendering bug rather
than as a mood.

Flipping is guarded on the mode actually changing, so it costs one boolean
compare per render and a repaint only on the click that selects a shady ticker.

### ✅ There are insects on the screen
Nine of them, pooled and built once at construction, parked invisible. While an
unlisted ticker is open they wander the terminal: a heading that drifts, a small
chance each frame of stopping dead for up to a second, wrapping off the edges
rather than popping. They do not react to the cursor and nothing ever explains
them.

Driven from **their own Heartbeat**, not from `render`. `render` is throttled to
`REDRAW_HZ`, and an insect updated eight times a second reads as a stuttering
rectangle rather than as something alive.

Measured live:

```
BTC honest:      shell=( 10, 18, 34)  skinned  0/27  bugs 0
NRML unlisted:   shell=( 10, 14, 10)  skinned 27/27  bugs 9
bugs that moved in 1.2s: 9 of 9
back to BTC:     shell=( 10, 18, 34)  skinned  0/27  bugs 0
```

### ✅ `Terminal.get()`
Added, mirroring `Phone.get()`. The terminal instance otherwise lives inside
`TradingTerminal.client`'s closure and no Studio probe can reach it, which made
this feature untestable — the first two verification attempts measured nothing
because `render` never runs while `self.visible` is false and there was no way to
open it from outside.

---

### 🟠 29 labels under 14px elsewhere in the terminal
Measured while checking the skin. **Not caused by it** — `_setShadySkin` writes
`BackgroundColor3` and nothing else, so it cannot move a `TextBounds`; these are
present in the navy state too.

The rail was fixed this session (ticker box 64 → 76, all twelve now at 14px) but
the rest of the terminal was never audited. 29 labels across the header, chart
meta, order ticket and positions table are below the owner's hard floor. Worth a
dedicated pass with the same method: open the terminal, walk
`shell:GetDescendants()`, print every `TextLabel` whose `TextBounds.Y < 14`.

### ⚪ Still not built from the shady brief
- the list sparkline diverging slightly from the real chart
- gaps in the candle series (needs lane C — `MarketStore` assumes continuity)
- `[SOURCE WITHHELD]` on headlines naming a shady ticker
---

## The shady tickers — BUILT — 2026-09-27

Supersedes the "Shady stocks — spec, NOT BUILT" entry below. Twelve assets now.

### ✅ BLDG and NRML exist, and they are mechanically different from each other
`Config.ASSETS` gained two entries via `table.insert`, appended rather than
written into the table another lane owns.

| | `BLDG` Steadman Holdings | `NRML` Normal Industries Ltd |
|---|---|---|
| shade | 1, somewhat | 2, super duper |
| volatility | 0.0009 | 0.0008 — quieter than GOLD, the quietest honest asset |
| burstWeight | 8 | 11 |
| burstMult | 20 | 28 |
| burstUp | 0.59 | 0.61 |
| burstRamp | 2.2s | 2.0s |
| burstPermanence | 0.55 | 0.60 |
| Heat/sec at full exposure | 0.35 | 1.10 |

### ✅ THE SPINE IS HEAT, NOT PRICE
Holding one accrues Heat **per second**, scaled by how much of the firm is in the
position. Sitting on it is the crime — which turns the question from "do I click
it" into "how long do I dare", and runs straight into the Heat → arrest pipeline
that already existed.

`Trade:shadyHeatRate()` → `Heat:setExposureProvider` → `Heat:tick`, applied once
a second and only while the market is open. Providers rather than references, so
Heat still does not know what a position is and Trade still does not know what
Heat is.

Measured live:

```
$100k of BTC open          -> 0.000 heat/s, heat unchanged after 4s
$20k  of NRML (10% of firm) -> 0.110/s      $50k (25%) -> 0.275/s
$100k of NRML (50% of firm) -> 0.550/s      $200k (100%) -> 1.100/s
8s holding NRML at full exposure: heat 0.0 -> 8.8   (expected 8.8)
5s holding NRML during SHOP:      heat 8.8 -> 8.8   (correctly stops)
```

Time to an arrest holding **half** the firm: NRML ~3 minutes of a 5-minute day;
BLDG ~2 full trading days. You can dip into NRML for twenty seconds all day. You
cannot live there.

### ✅ Three new per-asset knobs in MarketModel, all additive
None of this existed; bursts were market-wide, uniform-target, fixed-size and
fully mean-reverting.

- **`burstWeight`** — bursts are now picked by weight, not uniformly. The
  market-wide RATE is untouched, so this REDISTRIBUTES bursts rather than adding
  them; ten honest assets do not start convulsing because two shady ones arrived.
- **`burstUp`** / **`burstRamp`** — which way it leans and how fast it lands.
- **`burstPermanence`** — how much of a burst is REAL.

That last one is the load-bearing one and it was found by measuring. By default a
burst does not touch fair value, so `FAIR_VALUE_PULL` drags the entire spike back
out. First build of NRML had **the most violent candles in the game and a mean
day change of +0.23%** — every vertical came straight back and there was nothing
to be right or wrong *about*. Moving 60% of each burst into fair value is what
makes the spike stick.

### ✅ The edge comes from a biased coin flip, not a drift
First attempt gave them a fat `drift` (0.00028) for profitability. That draws a
straight diagonal line — the exact "y = x graph" shape the owner had already
objected to on the honest assets. Drift is now almost nothing (0.00002/0.00003)
and the edge comes from `burstUp` leaning the big lumpy moves. Same expected
value, right shape.

### The ladder, measured
$20k at x10 held 30s, LONG, 250 samples, friction and fees applied. % of stake:

| asset | win% | mean | spread | p5 | p95 |
|---|---|---|---|---|---|
| BTC (honest) | 40% | −2.19% | 10 | −18% | +15% |
| BRIK (honest, quiet) | 34% | −1.95% | 5 | −10% | +6% |
| **BLDG** (L1) | 34% | −1.97% | **12** | −19% | +21% |
| **NRML** (L2) | 38% | **−1.18%** | **19** | **−37%** | **+37%** |

- **BLDG** is a quiet asset with lottery tickets in it: BRIK's win rate and mean,
  but more than double its spread and tails of ±20%.
- **NRML** has the **best expected value on the board** and the **widest spread in
  the game** (19, beating DOGZ's 16), with ±37% tails. More profitable, far more
  often wrong — exactly the brief.

Every mean is still negative, which is correct: that is spread, slippage and
fees, and random trading is supposed to lose.

### ✅ An exposure bug caught by measuring
`margin / bank` counted a half-bank position as **100% exposure**, because margin
has already left the Bank when the position opens — stake $100k of $200k and the
balance is $100k, so the ratio is 1.0. It charged full rate for half the risk and
going all in silently clamped. Denominator is now balance + all committed margin:
the whole firm. Verified linear at 10/25/50/100%.

### ✅ The UNLISTED section
The rail now has a divider and two rows on near-black `(14,17,13)` with a sickly
green instead of navy and gold. Nothing says "danger" in words — the game never
explains it, they simply do not match, and not matching is the tell. Selecting one
lifts it toward green rather than gold, because gold is the house colour and these
are not the house. The rail header counts `10 LISTED`, not 12.

Two places had to be taught about it or they undid it every frame: the **layout
pass** rebuilds every row position from scratch on resize, and the **repaint**
rewrites every background. Both now honour the divider gap and the shady colours.

Measured live:

```
BTC..BRIK  y=0..234  bg=(24,40,68)     <- ten honest rows, 26px apart
UNLISTED   y=262     15px              <- the divider
BLDG       y=278     bg=(14,17,13)
NRML       y=304     bg=(14,17,13)
0 labels under 14px in the whole rail
```

### ✅ Every ticker symbol in the rail was rendering at 12px
Found while measuring the divider, and **pre-existing** — not introduced here.
The ticker box was 64px wide and `TextScaled` fits WIDTH as well as height, so a
five-letter symbol like STONK was width-limited long before it was
height-limited. All twelve measured 12px against a hard floor of 14.

Box widened 64 → 76 and the price column moved 76 → 88 to match, in both the
build and the layout pass. **Re-measured: all twelve at 14px, zero under the
floor.**

---

### ⚪ Not built yet, from the same brief
- **The bugs.** One or two small ones crawling across the terminal panel while a
  shady ticker is open. Client-only flourish, nothing depends on it.
- **The sparkline lies.** The list sparkline diverging slightly from the real
  chart. Needs coordinating with lane C, which owns MarketStore.
- **Gaps in the candle data.** Deliberately deferred: `TerminalUI` and
  `MarketStore` both assume a continuous series, so a one-bar hole has to be
  designed with lane C rather than dropped on them.
- **`[SOURCE WITHHELD]` on shady headlines.** News change, not started.

### ⚠️ Rojo sync races cost four build cycles this session
Starting a playtest immediately after writing a file boots the OLD code, silently.
It presented three different ways: an event gate that did not gate, an asset list
with ten entries, and a rail with no divider. **Stop play → verify the source in
the `Edit` datamodel → start play.** A two-line `Source:find` check on the files
just touched is enough and takes one call.
---

## Shady stocks — spec, NOT BUILT — 2026-09-27

**Nothing in this entry exists yet.** It was proposed in conversation and the
owner read the proposal as an implementation — "the new two stocks do not show
up" — so it is written down here to stop that happening twice. `Config.ASSETS`
still holds the original ten and nothing else.

Owner's corrections to the original sketch, 2026-09-27:
- they must be able to go **vertical in BOTH directions**, not just up
- **more profitable, but a much higher chance of being wrong**
- **one somewhat shady, one super duper shady** — two clearly different levels,
  not two of the same thing

### The two

| | `BLDG` — Steadman Holdings | `NRML` — Normal Industries Ltd |
|---|---|---|
| how shady | somewhat | super duper |
| pitch | a shell company that owns buildings nobody has seen | the name is the entire joke |
| shape | long flat stretches, then a vertical move either way | barely a chart. Mostly vertical. |
| Heat while held | slow | fast |

### What makes them mechanically different, not just re-skinned

1. **Heat accrues while you HOLD them, not when you trade them.** Sitting on one
   is the crime. This wires straight into the existing `Heat` → `ArrestStaging`
   pipeline and is the spine of the whole feature — everything else is dressing.
2. **Vertical both ways.** In `MarketModel` terms this is a high burst rate with
   a large burst size and near-symmetric `BURST_UP_CHANCE`, on an asset whose
   background volatility is LOW. Flat, flat, flat, gap. The existing burst
   machinery already does this; it has never been pushed this far.
3. **Higher expected return, much worse odds.** A positive `drift` with a wide
   outcome spread, so holding one is correct on average and ruinous often.
4. **They lie.** The sparkline in the market list does not quite match the real
   chart. A small divergence, never enough to be sure.
5. **Gaps in the data.** Occasional missing candles — a one-bar hole the ten
   honest assets never have.
6. **The wire will not cover them.** Every headline naming a shady ticker prints
   `[SOURCE WITHHELD]`.

### Presentation
Below the honest ten in the market list, visually separated: darker card, sickly
green on black instead of navy and gold, ticker in a monospace that does not
match the others. When a shady ticker is open, **one or two small bugs crawl
across the terminal panel** — never more than two, they do not react to the
player, and they leave when the panel closes.

### Open questions before building
- Does a shady asset count toward the quota normally? (Assumed yes.)
- Should the Heat rate scale with position size, or be flat per second held?
  Flat is more legible; scaled is more honest.
- The gaps in the data must not break `TerminalUI` or the new `MarketStore` —
  both assume a continuous candle series. This needs checking with lane C before
  it ships, not after.

---

## The interns, and an asset audit — 2026-09-27

### ✅ THE INTERNS — the chaos NPCs that were asked for and never built
Owner, 2026-09-27: *"I told you the story of the little little people walking
around just like causing chaos, you didn't add that to the game."* Correct, and
now built.

A swarm of knee-high interns — **2.35 studs against a 6.27-stud player** — shirt,
tie, and a head 35% too big, sprinting across the floor and leaving. They do
**nothing**: no Bank, no Heat, no price. Being pure noise is the point. This is a
comedy about a trading floor, and a trading floor with nobody running across it
is an empty room with charts in it.

Deliberately **not** the scene from the film it riffs on. The office chaos is the
funny part; the version where the joke is that small people are objects to be
thrown is not, and interns are a target that can take it. Flagged to the owner
rather than quietly swapped.

Three ways they differ from the SEC agent and the officers, all load-bearing:

- **They do not take the scene lock.** Visitors use a single-scene token so two
  set pieces never stack; the interns deliberately sit outside it, because chaos
  is allowed to happen *during* something else.
- **They wander**, picking a new point every ~1.6s inside a measured roam box
  (x −30..26, z −26..38, the open middle clear of the bull and the desks). A
  scripted path reads as commuting; a new destination every two seconds reads as
  causing chaos.
- **`CanCollide = false` on every part.** Four people trying to trade while eight
  interns shove them off their chairs is not funny twice.

Fires as `INTERN_SWARM`, a fortune event with a `kind` Fortune does not
recognise, so `_land` falls straight through to the announcement and touches
nothing mechanical. **Tier 0**, so it can fire on day one. It lands on the
**land** beat rather than the telegraph — the other two visitors arrive on the
warning because dread is the point there; here the surprise is.

Measured live:

```
spawned: 6      height 2.35   soles y=0.000 (dead on the floor)   speed 17-21
after 3s:       6 of 6 moving, median 11.4 studs travelled
asked 6 more:   8 on the floor — tops up to the cap, does not stack a second swarm
after 14s:      0 left
after the bell: 0 left
```

### ✅ A field shadowed a method and broke the whole call
`self.interns` (the array) and `SetPieces:interns()` (the method) had the same
name, so the field shadowed the method through the metatable and
`self:interns(...)` tried to call an array. It surfaced as
`Main:199: attempt to call a table value`, which points at the debug hook rather
than at the cause. Field renamed `internsOut`, with the reason written next to it.

### ⚠️ Rigs must be built in the EDIT datamodel
Cost a full build-and-test cycle. `INT_Intern` was first created through
`execute_luau` with `datamodel_type: "Server"` **during a playtest**, so it lived
in the runtime datamodel and was discarded the moment play stopped —
`ServerStorage.SetPieces` was empty again on the next run and the swarm silently
spawned nothing. Anything that must persist goes in through `Edit`.

---

### 📊 ASSET AUDIT — "some look like y=x, some look flat, is that designed?"
Asked for directly. Measured over 10 simulated Broker days at the current
`VOL_GAIN = 0.25`, one "bar" being one 3-second candle (~100 per day):

| asset | vol (config) | day range | \|day chg\| | flat bars | median bar | p99 bar |
|---|---|---|---|---|---|---|
| BRIK | 0.0014 | 1.8% | 1.0% | 24% | 0.11% | 0.67% |
| GOLD | 0.0011 | 2.1% | 1.0% | 25% | 0.11% | 0.67% |
| OIL | 0.0024 | 2.5% | 0.7% | 18% | 0.14% | 0.72% |
| STONK | 0.0031 | 3.0% | 1.1% | 17% | 0.15% | 0.90% |
| BTC | 0.0042 | 3.3% | 1.9% | 16% | 0.18% | 0.78% |
| VOLT | 0.0048 | 4.0% | 1.7% | 16% | 0.19% | 1.08% |
| BNN | 0.0068 | 4.7% | 1.7% | 12% | 0.22% | 0.91% |
| AERO | 0.0095 | 5.7% | 3.2% | 10% | 0.26% | 1.21% |
| MOON | 0.0074 | 5.8% | 3.0% | 10% | 0.25% | 1.05% |
| DOGZ | 0.0110 | 6.7% | 2.7% | 8% | 0.29% | 1.33% |

**Yes, it is designed.** Day range is monotonic in configured volatility (AERO
and MOON swap by a tenth of a point, which is sampling noise) and spans
**1.8% to 6.7%** — a 3.7x spread between the quietest and the wildest asset.

Answering the three specific observations:

- **"Slope is zero / no volatility."** Real, and intended: BRIK and GOLD have a
  quarter of their bars doing nothing at all and the tightest day ranges in the
  game. They are the safe assets. They are *supposed* to be boring.
- **"Flat then a huge spike."** Also real and also designed. The p99 bar is
  **4–6x the median bar** on every asset — that is the burst term plus the
  self-exciting volatility feedback, which is what makes a quiet tape suddenly
  gap. It is the model's signature behaviour, not a glitch.
- **"y = x graphs."** This one is a genuine open question, see below.

### 🟠 Straight-line stretches are the trend phase, and it may be too long
`MarketModel` rolls a trend phase per asset lasting `PHASE_MIN..PHASE_MAX` =
**45 to 110 seconds**, with a steady drift for its duration. A 300-second day is
therefore made of roughly three to six phases — and a 110-second phase on a
300-second day is a THIRD of the session pointing one way at a constant slope.
Drawn at 3s a candle, that is a straight diagonal line about 37 candles long.

So "y = x" is the trend system doing exactly what it says, at a duration that
may be too long a fraction of the day to read as a market rather than a ramp.
Not changed — it is a feel call and wants a playtest, not a measurement. If it
should be choppier, `PHASE_MIN`/`PHASE_MAX` in `Config.MARKET` are the dial, and
halving both is the obvious first try.

---

## Event tiers, the day ramp, and attribution — 2026-09-27

### ✅ 🟠 Every event now has a severity, and day one cannot hurt you
`Config.EVENT_TIERS`. Two tables could not do this before: `Config.EVENTS` rows
carried `minDay` and `weight`, `Config.FORTUNE_EVENTS` rows carried a bare
`good` boolean and nothing else. Half the events were day-gated, half were not.

Severity lives in one appended table rather than as a field on each row, for two
reasons: the whole ladder is readable in one place, which is the only way to keep
it consistent; and both tables get the same treatment without either being edited
by this lane.

| tier | meaning | events |
|---|---|---|
| 0 | not harmful, never gated | CLIENT_TIP, FEE_HOLIDAY, PARACHUTE, HOT_HAND, LOST_FILE, WHALE_BUY, BULL_RUN |
| 1 MINOR | costs a little or restricts you, never takes the wheel | MARGIN_HIKE, SEC_LOBBY |
| 2 SERIOUS | real money, or a restriction you cannot trade around | YACHT_BILL, NOISE_COPS, FLASH_CRASH, FED_SHOCK, SHORT_SQUEEZE |
| 3 MAJOR | a large chunk of the bank, or your agency, removed | FAT_FINGER, EXCHANGE_OUTAGE, RUG_PULL |

`Config.EVENT_RAMP = { 0, 1, 2, 2, 3 }` — the worst tier allowed on each day.

### ✅ Difficulty decides how fast it gets bad, not whether day one bites
`Config.EVENT_RAMP_SHIFT` shifts the day the ramp is read at: Intern −1, Broker
0, Shark +1, Wolf +2.

| | d1 | d2 | d3 | d4 | d5 | d6+ | run |
|---|---|---|---|---|---|---|---|
| Intern | 0 | 0 | 1 | 2 | 2 | — | 5 days |
| Broker | 0 | 1 | 2 | 2 | 3 | 3 | 7 days |
| Shark | 0 | 2 | 2 | 3 | 3 | 3 | 10 days |
| Wolf | 0 | 2 | 3 | 3 | 3 | 3 | 14 days |

**Intern never sees a MAJOR event at all**, which is the right shape for a
five-day easy mode and falls out of the shift rather than being special-cased.

**Day one is clamped to tier 0 on every difficulty**, and the shift may not reach
it. Without that clamp Shark started at MINOR and Wolf started at SERIOUS on the
first day — exactly the thing the ramp was asked to prevent. Caught by printing
the table before trusting it.

Blessings are never gated. A day one with nothing in it at all is not a gentle
day, it is a dead one — so WHALE_BUY and BULL_RUN still fire.

The tier sits **alongside** `minDay` rather than replacing it. They answer
different questions: `minDay` is "this makes no sense before the run has shape",
the tier is "this is allowed to hurt this much yet". Either can hold an event
back.

Measured live on both pipelines:

```
FORTUNE, Broker            MARGIN_HIKE  YACHT_BILL  FAT_FINGER  CLIENT_TIP
  day 1  (max 0)           false        false       false       true
  day 2  (max MINOR)       true         false       false       true
  day 3  (max SERIOUS)     true         true        false       true
  day 5  (max MAJOR)       true         true        true        true

MARKET, Events:_eligible
  Intern day 1 (max 0): BULL_RUN, WHALE_BUY
  Broker day 3 (max 2): BULL_RUN, FED_SHOCK, FLASH_CRASH, SHORT_SQUEEZE, WHALE_BUY
  Wolf   day 3 (max 3): BULL_RUN, EXCHANGE_OUTAGE, FED_SHOCK, FLASH_CRASH, SHORT_SQUEEZE, WHALE_BUY
```

### ✅ An unclassified event can no longer sneak onto day one
`Fortune.new` walks both tables at startup and warns for anything missing from
`Config.EVENT_TIERS`, because an unclassified event silently defaults to ungated.
Prints `[Fortune] 10 fortune + 7 market events, all classified` when clean.
Fortune's own gate also treats an unknown id as MAJOR rather than as zero.

### ✅ 🟠 "An event fired and I do not know what caused it"
Three systems can put a banner on screen — Events, Fortune and the bull — and
until now they rendered identically. Every packet is now **signed at the one
place it leaves its service**: `Events:_fire` and `Fortune:_announce` stamp
`source` and `tier` onto the payload, so no call site can forget.

- Events → `THE MARKET`
- Fortune → `THE FIRM`
- rubbing the bull → `THE BULL`

The banner kicker carries who, and a right-aligned label carries how bad, in the
down colour for MAJOR. Measured live:

```
telegraph  source=THE FIRM tier=3
   16px  "THE FIRM   ·   INCOMING"
   35px  "THE NEW INTERN HAS A KEYBOARD"
land       source=THE FIRM tier=3
   16px  "THE FIRM   ·   FAT FINGER"
   16px  "MAJOR"
   35px  "THE INTERN HALF-CLOSED YOUR BIGGEST TRADE"
   19px  "He meant to fetch coffee. He hit SELL instead. At the worst price.  (BTC x10, -$1000)"
```

### ✅ The event banner was rendering at 7px
Found while checking the above. Every label in the banner is TextScaled into a
fixed-height box, so a long line does not wrap — it **shrinks**. The blurb row
measured **7px** and the kicker **13px**, against the owner's hard floor of 14.
The blurbs were always long and the box was always 14 tall; nobody had measured
it. This is the same class of bug as the run-ending cards earlier today.

Banner 92 → 124 tall, kicker 14 → 18, blurb 14 → 36 with `TextWrapped = true`.
Severity went into its own right-aligned label rather than being appended to the
blurb, because appending it made the longest line in the banner longer still.
**Re-measured: 0 labels under 14px.**

---

### ⚪ Severity is a judgement, and it is written down so it can be argued with
Each tier assignment has its reasoning next to it in `Config.EVENT_TIERS`. The
three least obvious:

- **SEC_LOBBY is MINOR** despite being the scariest-sounding curse. It costs
  Heat and nothing else, and Heat is a slow burn you can work off — the set
  piece makes it *feel* worse than it is, which is the joke.
- **SHORT_SQUEEZE is SERIOUS, not MAJOR**, even at +15.5%: it only hurts if you
  were short BNN, so most of the time it is a spectator event.
- **RUG_PULL is MAJOR** because its scope is `held` — it is the only event in
  the game that specifically targets something you own.

### ⚪ Tiers are absolute percentages, not multiples of measured noise
Worth revisiting if the market is ever retuned again. Today it is safe: the
retune landed the day range at 3.9% and typical 8-second noise at 0.28%, so a
−7.5% FLASH_CRASH is roughly twenty-five times a noise window and a SERIOUS
event genuinely reads as serious. If `Config.MARKET.VOL_GAIN` moves, re-run the
news-visibility measurement before trusting these tiers.

---

## The market retune — 2026-09-27

The market had never been calibrated against its own design target. Fixed with
one number, derived rather than guessed. Everything below is measured; the
method is in the previous entry and is re-runnable.

### ✅ 🔴 `Config.MARKET.VOL_GAIN` — the dial that actually exists now
`MarketModel`. The previous entry established that `Config.VOLATILITY_SCALE` is
read by nothing in the model, that the market ran at roughly ten times target,
and that **no single existing constant controls the day range** — `BAND_GAIN`
is commented "this is the day-range dial" and cutting it seven-fold moved the
range 18.0% → 15.5%.

So rather than hunt for a constant to blame, the model now takes a **similarity
transform**: every quantity measured in LOG-PRICE is multiplied by one gain;
every dimensionless gain, rate, ratio and clamp is left alone. Price paths come
out geometrically similar — same trends, same levels, same stop cascades, same
patterns — just smaller. Nothing is smothered, because no force is weakened
*relative to* any other force.

The list is a **units** test, not a taste test. A constant is scaled if and only
if it is a log-price or a log-price-per-second:

| scaled | not scaled |
|---|---|
| `BANDS[].sigma`, `VALUE_DEADBAND`, `IMPACT`, `STOP_TRIGGER`, `LEVEL_TOLERANCE`, `FAIR_WANDER`, `TREND_DRIFT`, `EXTENSION_REF`, `MOM_REF_RETURN`, `NOISE_SIGMA`, `LEVEL_SWING_REVERSAL`, `RET_CLAMP`, `difficulty.burstSize` | every `*_GAIN`, every `*_MEMORY` / `*_TAU` / `halfLife`, `LIQUIDITY_*`, `EXCITE_*`, `MOM_CLAMP`, `LIQ_THRESHOLD`, `SENTIMENT_GAIN`, `BAND_GAIN`, `ASSET_VOL_REF`, `AMP_*` |

`IMPACT` is in the scaled list and that is the load-bearing one: it converts
dimensionless order flow into log-price, so it carries the units and has to
scale or the transform does not close. Scaling the wander without it makes price
overshoot a target that is no longer moving.

**News and events are deliberately NOT scaled.** A headline moves fair value by
an absolute fraction from Config, and shrinking the market around it is the
entire point.

`BANDS` is scaled into a **copy** — `Config.MARKET.BANDS` is shared, and
mutating it would compound the gain every time the module is re-required.

### The sweep, and the number

| VOL_GAIN | \|close−open\| | day range | worst 8s |
|---|---|---|---|
| 1.00 (as shipped) | 4.98% | 17.2% | 9.44% |
| 0.50 | 4.24% | 9.2% | 4.96% |
| 0.35 | 1.96% | 5.5% | 3.10% |
| **0.25 (chosen)** | **1.51%** | **3.9%** | **2.39%** |
| 0.18 | 1.06% | 3.1% | 1.61% |
| target | 1–2% | 3–6% | — |

**`Config.MARKET.VOL_GAIN = 0.25`.**

### ✅ The number that actually mattered: news is visible again
A +3% headline on BTC, price measured over 30 seconds, against a no-news control
run over the same 30 seconds from the same state, 25 trials:

| | news move | no-news control | ratio |
|---|---|---|---|
| gain 1.00 | +3.33% | 1.87% | **1.8x** |
| gain 0.25 | +2.59% | 0.36% | **7.3x** |

At 1.8x a headline is indistinguishable from the tape, which is why events felt
arbitrary and why `NEWS_LEAD_TIME` — the four seconds where the room knows
something the chart does not — bought nothing. At 7.3x it is unmistakable.
DESIGN.md §5's signal-versus-noise pillar can function for the first time.

Typical eight-second movement went from ~9% to **0.28%**.

### ✅ Leverage became playable without touching the ladder
Same 300-position-per-rung harness as the previous entry, Broker, 20s holds:

| lev | liquidated, gain 1.00 | liquidated, gain 0.25 | mean, 1.00 | mean, 0.25 |
|---|---|---|---|---|
| x10 | 11% | **0%** | −13.2% | −5.3% |
| x25 | 49% | **2%** | −28.9% | −16.2% |
| x50 | 76% | **17%** | −42.6% | −13.1% |
| x100 | 87% | 64% | −47.2% | −52.1% |

x25 was liquidating half the time inside twenty seconds; it now liquidates 2% of
the time. **x100 is left harsh on purpose** — at x100 a 0.9% adverse move is
fatal and the 99th-percentile eight-second move is 1.6%, so it stays exactly the
lottery ticket it is sold as.

Means are still negative across every rung, which is correct: that is spread,
slippage and fees. Random trading is supposed to lose. What changed is that the
structure is now readable at a 4% day range with 0.3% noise, so reading it can
beat the friction.

### ✅ Difficulty still separates, and the live path matches the harness

| | day range med | p90 | 8s med | 8s p99 |
|---|---|---|---|---|
| Intern | 4.1% | 6.7% | 0.24% | 1.48% |
| Broker | 3.9% | 7.1% | 0.28% | 1.62% |
| Shark | 4.5% | 7.3% | 0.34% | 1.95% |
| Wolf | 4.6% | 7.8% | 0.38% | 2.24% |

Verified against the **live** game, not just the offline harness — 40 seconds of
real trading through `Market:step`:

```
BTC    range 3.26%   worst 8s 2.49%
DOGZ   range 2.19%   worst 8s 1.60%
BRIK   range 1.57%   worst 8s 1.52%
```

Same magnitudes as the sim predicts for a fraction of a day. The offline harness
and the live path agree, which is what makes every number above trustworthy.

### ✅ The volume bars would have rendered quarter-height forever
`client/UI/Terminal.luau`. The fake volume estimate is the only place in the
client carrying a volatility constant: it divides a candle's range by an
expected range built from `Config.VOLATILITY_SCALE`. With the market a quarter
of its old size and the expectation unchanged, every bar would have shrunk to a
quarter height permanently. It now carries `VOL_GAIN` too, so the ratio survives
the retune.

---

### ⚪ Difficulty separates on character, not on size
Day range runs 4.1% (Intern) to 4.6% (Wolf) — a 12% spread. It was 16.7% to
20.5% before, a 23% spread, so this is not new. `volatilityMult` only spans
0.85–1.30 and only multiplies part of the motion.

Arguably correct: DESIGN.md §4 says difficulty should change the market's
*character* — `trendPersistence`, `burstsPerMin`, `correlation` — not its size,
and none of those show up in a day-range number. The eight-second figure does
separate properly (0.24% → 0.38%, a 58% spread). Flagging rather than changing,
because "Wolf should feel bigger as well as meaner" is a design call.

### ⚪ `Config.VOLATILITY_SCALE` is still there and still dead
Left in place with a note pointing at `VOL_GAIN`, because a reader looking for
the volatility dial will find that name first and needs to be told. Its only
reader is the volume estimate above. Safe to delete along with that expression
whenever someone wants to.

---

## Volatility and leverage, measured — 2026-09-27 (before the event tiers)

Andrew asked two things: fold a volatility measurement into the event work,
and is leverage / the stop loss balanced. Both answered with numbers below.
**Nothing was retuned** — every finding here is a measurement, because the
decisions they imply are hers.

Method: `MarketModel` stepped offline at the real 6 Hz for whole 300s days, the
same `SIM_DT` the live `Market:step` uses, 6-12 simulated days per row. This was
checked against live behaviour and agrees.

### 🔴 The market runs at roughly ten times its design target
`DESIGN.md` §4 and `Config.VOLATILITY_SCALE`'s own comment both name the target:
*"Reference frame 05 shows daily moves around 1-2%, and that is the target:
small base moves so LEVERAGE supplies the drama, not raw volatility."* A later
tuning pass in this log claims it was brought to a 3-6% day range.

Measured now, day RANGE (high to low across one 300s day), median across all ten
assets:

| difficulty | day range (median) | p90 | \|close-open\| | worst 8s window |
|---|---|---|---|---|
| Intern | 16.7% | 28.9% | 7.0% | 8.2% |
| Broker | 15.6% | 28.2% | 4.4% | 9.5% |
| Shark | 19.3% | 34.1% | 6.0% | 9.3% |
| Wolf | 20.5% | 32.5% | 5.9% | 12.4% |

**An eight-second window moves 8-12%.** That is more than the entire intended
range of a five-minute day, in eight seconds.

Note also how little difficulty separates: Intern 16.7% vs Wolf 20.5%. The
volatility dial is not doing the work the difficulty table says it does.

### 🔴 `Config.VOLATILITY_SCALE` is dead
Grepped across the whole of `src/`. The only reader is
`client/UI/Terminal.luau:365`, a label. **`MarketModel` never consults it.**

The per-asset `volatility` fields are only used as a *ratio* against
`T.ASSET_VOL_REF` to set relative amplitude between assets, so scaling them all
together would not move the market either. The documented "one dial for the
whole market's nerve" controls nothing.

This log records a fix for exactly this bug ("Market volatility dial did
nothing... Now scales with the dial. Day ranges went from 30-66% to 3-6%").
`MarketModel` has since been rewritten into the forces/book/levels model and the
dial was lost in the rewrite.

### 🟠 There is no single day-range dial to put back
`MarketModel`'s `T.BAND_GAIN` is commented *"This is the day-range dial"*. It is
not. Each constant moved alone, 6 days each, Broker:

| change | day range | worst 8s |
|---|---|---|
| baseline | 18.0% | 9.4% |
| `BAND_GAIN` 0.85 → 0.12 (7x cut) | 15.5% | 7.8% |
| `NOISE_SIGMA` /4 | **14.5%** | **3.6%** |
| `MOM_REF_RETURN` x3 | 15.3% | 5.9% |
| `MOM_CLAMP` 2.5 → 0.8 | 17.2% | 7.6% |
| `RET_CLAMP` 0.06 → 0.012 | 18.6% | 7.2% |
| `SENTIMENT_GAIN` 0.45 → 0.15 | 18.1% | 8.4% |
| `EXTENSION_REF` x3 | 18.1% | 10.0% |

No constant moved 3-4x shifts the day range more than about three points. The
range is emergent from the interaction of the crowds, which is consistent with
the model's own "forces, not shapes" philosophy — it just means nobody ever
calibrated the output.

**The one genuinely separable lever is `NOISE_SIGMA`**: cutting it 4x takes the
worst 8-second window from 9.4% to **3.6%** while barely touching the day range.
Short-term noise and day range are different knobs, and short-term noise is the
one that decides whether news can be seen.

### 🔴 This is why events and news feel arbitrary
`Config.NEWS_SIGNAL` headlines are worth 3-6%. `Config.EVENTS` magnitudes run
-7.5% (FLASH_CRASH) to +15.5% (SHORT_SQUEEZE). Against a market that moves
8-12% in eight seconds of nothing happening:

- A 3% headline is **smaller than the noise it arrives in**. The whole
  signal-versus-noise pillar (DESIGN.md §5) cannot function — there is no way
  for a player to tell a real move from the tape.
- `Config.NEWS_LEAD_TIME`, the four seconds where the room knows something the
  chart does not, is inside a window that routinely moves further than the news
  will.
- A FLASH_CRASH is about one and a half noise-windows deep.

So the fix for "an event fired and I do not know what caused it" is only partly
attribution in the UI. The other half is that **the event is currently invisible
in the data**.

### ⚪ What this means for the event tiers
Tiers should be defined as multiples of *measured* noise, not as absolute
percentages, or they will need redoing the moment the market is retuned. Either:
1. retune the market to the 1-2% daily target first, then set tier thresholds in
   absolute percent; or
2. express tiers relative to the day's realised volatility, so they survive
   retuning.

Recommend (1), because a market this violent makes several other systems
unmeasurable — see leverage below.

---

### 🔴 Leverage is not balanced, and it fails in the opposite direction to the one assumed
Andrew's read was that a trade can only lose about 10% and that high leverage
is close to a free option. Measured: the reverse. 400 positions per rung, biggest
stake each margin tier allows on a $200,000 bank, held 20 seconds, with spread,
slippage, fees and liquidation all applied. Figures are **percent of the stake**:

| lev | stake | win % | liquidated % | p10 | median | p90 | mean |
|---|---|---|---|---|---|---|---|
| x1 | $100,000 | 44% | 0% | −6% | −0% | +5% | −0.5% |
| x5 | $100,000 | 42% | 0% | −28% | −4% | +21% | −3.3% |
| x10 | $100,000 | 42% | 10% | −84% | −8% | +48% | −9.2% |
| x25 | $50,000 | 32% | **50%** | −100% | −86% | +93% | −30.4% |
| x50 | $10,000 | 22% | **74%** | −100% | −100% | +148% | −31.1% |
| x100 | $5,000 | 9% | **91%** | −100% | −100% | **−100%** | −54.6% |

At x100 you are liquidated **91% of the time inside twenty seconds**, and even
the 90th-percentile outcome is a total loss. That is not a lottery ticket, it is
a shredder with a queue. x25 liquidates half the time.

The cause is directly upstream: at x25 a 3.6% adverse move liquidates you, and
the market covers 3.6% in about four seconds. **Leverage cannot be balanced on
top of a market moving this fast** — the ladder above x10 is unplayable for
reasons that have nothing to do with the ladder.

Win rate below 50% even at x1 (44%) is correct and expected: that is spread,
slippage and fees taking their cut, exactly as a real desk would.

### 🟠 The liquidation bar says 90%. Settlement takes 100% or more.
`Trade:checkLiquidations` fires when unrealised PnL reaches
`-margin * LIQUIDATION_THRESHOLD` (0.90). `closePosition(id, true)` then clamps
`net` to **at most** `-margin`, and `LIQUIDATION_OVERSHOOT_MAX` allows up to
1.5x the stake to be taken, with the excess coming out of the shared Bank.

Measured live, $10,000 at x50:

```
bar fired at -99% of margin       (checked at tick rate, so it gaps past 90%)
position closed: true
bank $390,000 -> $389,698          returned -$302 on a $10,000 stake
=> the player lost 103% of the stake, having watched a bar that stops at 90%
```

Two separate things here, and only the first is clearly a bug:
1. **The player is never told.** A bar that reads "90% is the limit" and then
   takes 103% of the stake plus a bite out of the shared Bank is a UI that lies.
   Either the bar should show the real exposure or the overshoot should be
   named when it happens.
2. The overshoot itself is deliberate (`LIQUIDATION_OVERSHOOT_MAX` exists on
   purpose, so a gap through the level costs more than a clean stop) and is
   realistic. Whether it should survive is a design call, not a bug.

Not changed, pending a decision.

---

## The run lane, part 2 — quota floor and margin tiers — 2026-09-27

### ✅ 🟠 Day 1 was free  *(decided: anchor the curve to the starting bank)*
`Config.getQuota`. The quota is checked against Bank BALANCE, which starts at
`STARTING_BANK` ($50,000) and persists across days, so a day-one quota below the
opening balance was passed by doing nothing. Intern asked $28,000 and Broker
asked $40,000.

Now `quota = STARTING_BANK + 40_000 * day^1.55 * difficultyMult`. **The growth
term is what difficulty scales; the floor is not.** So day one always demands
real profit equal to the old day-one number, and the back half of the curve —
which is already tuned — barely moves.

| difficulty | day 1 quota | profit needed on day 1 | final day |
|---|---|---|---|
| Intern | $78,000 | +$28,000 | $389,000 |
| Broker | $90,000 | +$40,000 | $867,000 |
| Shark | $108,000 | +$58,000 | $2,108,000 |
| Wolf | $130,000 | +$80,000 | $4,832,000 |

Broker curve: $90k · $167k · $270k · $393k · $535k · $693k · $867k.

---

### ✅ The "$50k at 100x" exploit was already dead. What replaced it was worse.
Andrew asked for a better blocker against one max-size max-leverage play
resolving a run. Measured first, before building anything — and the exploit does
not exist any more. The RISK block closed it. Her exact scenario, on a $500,000
bank:

```
opened: $50,000 x100 = $5,000,000 notional
unrealised the instant it opens:  -$102,022   (-204% of margin)
t=1s  POSITION GONE (liquidated)
```

Slippage is charged per $1M of notional and paid **both** on the fill and at the
mark, so the cost of a position grows with the SQUARE of its size. Past a certain
notional the position is already through the liquidation threshold before the
price has moved at all.

**But the game accepted that order.** It took the full $50,000 margin and closed
the position on the next tick, with no warning and no way to react. That is a
silent trap, and it is a worse player experience than the exploit the size limits
were added to prevent. Mapped at a $1,000,000 bank:

| stake | lev | notional | opens at | verdict |
|---|---|---|---|---|
| $5,000 | x100 | $500,000 | −26% | playable |
| $20,000 | x100 | $2,000,000 | −86% | one tick from death |
| $25,000 | x100 | $2,500,000 | **−106%** | DEAD ON ARRIVAL |
| $50,000 | x100 | $5,000,000 | **−204%** | DEAD ON ARRIVAL |
| $100,000 | x50 | $5,000,000 | **−102%** | DEAD ON ARRIVAL |

### ✅ MARGIN TIERS — the desk gives you size or leverage, never both
`Config.MARGIN_TIERS`. This is how every real leveraged exchange works: maximum
leverage steps DOWN as position size steps up, because a bigger position is
harder to unwind. It is not a game rule bolted on to stop an exploit; it is *the*
rule, and stating it out loud is what turns the limit from a slippage cliff you
discover by falling off it into a number you can read before you commit.

Ceilings are on **notional in dollars**, not on a multiple of the Bank, because
slippage is driven by absolute size — this is about how much of the market you
are trying to move, not how rich you are.

| notional up to | max leverage |
|---|---|
| $500,000 | x100 |
| $1,000,000 | x50 |
| $2,500,000 | x25 |
| $6,000,000 | x10 |
| above | x5 |

Tuned so the worst legal opening drawdown at any rung is about a quarter of
margin. Measured after: worst accepted case is −26% (x100 at $5,000) and −24%
(x10 at $600,000). Every dead-on-arrival case above is now refused, with a
message that names the leverage you CAN have rather than just saying no:

```
$50,000 x100   ->  $50,000 IS TOO BIG FOR x100 — MAX x25 AT THIS SIZE
$100,000 x50   ->  $100,000 IS TOO BIG FOR x50 — MAX x25 AT THIS SIZE
$250,000 x25   ->  $250,000 IS TOO BIG FOR x25 — MAX x10 AT THIS SIZE
```

Her scenario under the new rule: $50,000 buys x25, so $1.25m of notional instead
of $5m. A 3% move makes about $15,000 — proportionate, and it takes more than one
trade to make a day.

**100x is untouched on a small stake**, which is the whole point of having it.
$5,000 at x100 is still there and still swings ±100% of margin on a 1% move.

### ✅ The rule lives in ONE place and the terminal knows it
`Config.maxLeverageForStake(margin)` — in Config, not in Trade, because the
TERMINAL has to ask the same question to grey out the chips. A limit the client
does not know about is a limit the player discovers by being refused, which is
the exact failure being fixed. `Trade` delegates to it; the server is still the
authority, it just is not a second copy of the arithmetic that can drift.

In the terminal, leverage chips above the tier for the current stake render dim
and stop responding, and raising the stake past a tier boundary **walks the
selection down with it** rather than leaving it parked on a chip that would be
refused on submit. The order line names the ceiling: `MAX x25 AT $50,000`.

Verified from inside the client VM — the two agree exactly:

```
$1,000      max x100    x1 x5 x10 x25 x50 x100
$10,000     max x50     x1 x5 x10 x25 x50 [x100]
$50,000     max x25     x1 x5 x10 x25 [x50] [x100]
$500,000    max x10     x1 x5 x10 [x25] [x50] [x100]
$1,000,000  max x5      x1 x5 [x10] [x25] [x50] [x100]
```

### ✅ A backstop, and a bug caught in it
`Config.MAX_OPEN_DRAWDOWN_FRAC = 0.5` — an order is refused outright if the fill
alone would eat half the room the position has before liquidation. With the tiers
in place this should be unreachable, so the message says so: if a player ever
sees `TOO BIG FOR THIS MARKET`, the tier table has a hole in it.

The tier explanation in the terminal was first written as a branch **inside** the
can-I-trade chain, above `not affordable`, where it swallowed
`NEED $x · HAVE $y` and left LONG and SHORT lit on a stake the Bank could not
cover. It now runs after the chain and may only relabel an order that is
otherwise fine.

---

### 🟠 A requested +3% shock barely moves the price, and ordinary volatility swamps it
Found while trying to test the leverage scenario, not chased. `market:shock("BTC", 0.03)`
followed over 8 seconds:

```
t~0.25s  +0.22%      t~2s  -0.29%
t~0.50s  -0.29%      t~3s  -0.25%
t~1.00s  +0.45%      t~5s  -3.03%
                     t~8s  -2.43%
```

Two things in that trace, both worth a look from the market lane:
1. The requested **+3%** never appears. ISSUES records a fix that was supposed to
   take shocks to ~90% of the requested move and settle at ~60%; that is not what
   this shows.
2. BTC moved **−3% in eight seconds** of ordinary trading. `DESIGN.md` §4 and the
   volatility pass both aim at a 3–6% range across a whole 5-minute day. If a
   single 8-second window can cover the entire intended day range, the day has no
   shape and news cannot matter — a headline worth 3% is indistinguishable from
   noise.

Not touched, because it belongs to the market model rather than the run lane, and
because fixing volatility before measuring a full day would be guessing.

---

## The run lane, part 1 — a run can now be won — 2026-09-27

### ✅ 🔴 The game had no win condition
`Services/Round.luau`. `Round:tick()` looped PREP → TRADING → SETTLEMENT →
DEBRIEF → SHOP → PREP with no upper bound. The only exit was `_collapse()`,
fired on a missed quota. **Every run any player could have had ended in a loss,
because losing was the only ending that existed.**

Difficulty now sets a day cap and passing the last day goes to a new terminal
phase, `CASHOUT`, instead of `DEBRIEF`. You got out with the money, which is the
fantasy the game is named after.

| difficulty | days | final-day quota | vs the $50,000 start |
|---|---|---|---|
| Intern | 5 | $339,000 | 6.8x |
| Broker | 7 | $817,000 | 16.3x |
| Shark | 10 | $2,058,000 | 41.2x |
| Wolf | 14 | $4,782,000 | 95.6x |

Andrew's call (2026-09-27): easy is about five days, the tier above is about
a week, and the two above climb from there. Kept finite on all four rather than
going open-ended at the top, so every difficulty has a finish line that can
actually be reached — an endless mode is a separate thing if it is ever wanted.

Day counts live in `Config.RUN.DAYS`, keyed by difficulty id rather than added
as a field on `Config.DIFFICULTIES`, because another lane owns that table and
this block is append-only. An id with no entry falls back to `DEFAULT_DAYS`
rather than to infinity: a run with no finish line is the bug being fixed here
and must not be reachable by adding a difficulty and forgetting a number.
**Verified** — an unknown difficulty id resolves to a real cap, not to nil.

### ✅ Both endings are now the same shape
`_cashOut()` is deliberately parallel to `_collapse()` in every mechanical
respect: same terminal `running = false`, same frozen market, same positions
force-closed, same `RunSummary` on the same remote, same return to LOBBY on the
tick after the card. The only difference is a `survived` flag, and there is
exactly one reader of it in each of `Save` and `Alerts`. Keeping the shapes
identical is what stops "we won" becoming a second, half-maintained code path.

There is deliberately **no DEBRIEF before a cash-out**. The cash-out screen *is*
the debrief, with the whole run in it instead of one day; stacking two summary
screens back to back buries the one that matters.

### ✅ An off-by-one that would have quietly underpaid every winning run
`_buildSummary()` hardcoded `daysSurvived = day - 1`, which is right for a
collapse (the current day is the one that killed you) and wrong for a cash-out
(the current day was passed). Save pays per day survived, so that single
expression is the difference between a winning run paying for its last day and
silently not. It now takes the ending as an argument.

`Round:runSummary()` also used to rebuild the summary from scratch, which would
have re-derived `survived` from nothing and reported every winning run as a
loss. It now returns the summary the ending actually built.

**Measured, both endings, end to end:**

```
[Round] refusing to start day 6 of a 5-day run
[Save] the owner finished a run: 5 day(s) on Intern  -> $23,200   (cashed out)
[Save] the owner finished a run: 2 day(s) on Broker  -> $10,750   (collapsed)
```

- cash-out: survived=true, daysSurvived=**5** (not 4), dayCap=5, overflow $50,000
- collapse on day 3: survived=false, daysSurvived=**2**, overflow read from the
  last day actually passed ($90,000)
- 5 x $2,500 + $50,000 x 0.04 = $14,500, x1.00 payoutMult, **x1.6 survived** = $23,200 ✓

### ✅ Surviving pays better than being carried out
`Config.RUN.SURVIVED_MULT = 1.6`, applied in `Save:awardRun`. Without it, once
the next quota is clearly out of reach the optimal play is to stop trying,
because a collapse on day 6 of 7 pays exactly what cashing out on day 7 would.
Measured at the same day count on Broker: **$21,875 collapsed vs $35,000 cashed
out.**

### ✅ The finish line is now visible
Every `PhaseChanged` packet **and** the late-joiner snapshot carry `dayCap` and
`finalDay`. A player who cannot see how many days are left cannot decide whether
to push for one more leveraged swing or sit on what they have, which is the
entire decision the back half of a run is made of.

- HUD reads `DAY 3 / 7`, or **FINAL DAY** in gold on the last one.
- The shop bar reads `DAY 3 OF 7 CLOSED · 4 LEFT`.
- PREP announces `DAY 3 OF 7 — QUOTA $220,000`, or `FINAL DAY — QUOTA $817,000`.
- The opening-bell toast becomes `FINAL DAY — MAKE THE NUMBER AND GET OUT`.

### ✅ CASHOUT is terminal everywhere, not just in Round
Adding a second terminal phase meant auditing everything that treated
`COLLAPSE` as "the run ended". Three places needed it and one did not:

- `Main` — pays out on both endings now, through one branch.
- `Heat` — releases jailed players on both. A player in the cell when the firm
  cashed out would otherwise still have been in it in the lobby.
- `Interactables` — clears open newspapers and restores flipped desks on both. A
  desk flipped on the last day would otherwise still be on its side afterwards.
- `Interactables:_phaseAllows` deliberately left alone: the toys stay live
  through the cash-out card, because firing the money gun at the win screen is
  the correct behaviour.

`Party.luau:93` also mentions COLLAPSE but is inside its header comment block,
not live code — checked, so there is no double payout.

### ✅ The two cards that end every run had unreadable text
`UI/Alerts.luau`. The kicker and the value caption rendered at **11–12px**
against the owner's hard floor of 14. The `track` helper letter-spaces them
(`S T O N K  S T R E E T`), which drops the rendered cap height well below the
nominal `TextSize`. These sit on the two screens that end every single run, so
they were the most-looked-at text in the game that nobody could read. Now 15px
nominal, **measured at 14px on screen, 0 labels under 14 on the card.**

---

### 🟠 DAY 1 IS FREE — you pass it by doing nothing
Found while computing the curve above, not previously logged.

`Config.getQuota(day, mult) = 40_000 * day^1.55 * mult`, and the quota is
checked against **Bank balance**, which starts at `Config.STARTING_BANK` =
$50,000 and persists across days. So:

| difficulty | day 1 quota | starting bank | outcome |
|---|---|---|---|
| Intern | $28,000 | $50,000 | **passes with no trades** |
| Broker | $40,000 | $50,000 | **passes with no trades** |
| Shark | $58,000 | $50,000 | needs $8,000 |
| Wolf | $80,000 | $50,000 | needs $30,000 |

Two ways out, both one line, needs a decision:
1. **Lift the curve above the starting bank** — e.g. base $40,000 → $65,000.
   Day 1 Broker becomes $65,000 (needs $15,000 of profit) but every later day
   scales with it and the day-7 number goes from $817,000 to $1.33m.
2. **Anchor the curve to the bank** — `STARTING_BANK + 40_000 * day^1.55`.
   Day 1 Broker becomes $90,000 (needs $40,000), day 7 becomes $867,000. The
   late game barely moves; only the early days get harder.

Option 2 is the smaller change and keeps the tuning already done on the back
half of the curve. Not applied — it is a balance call.

### ⚪ Leaderboard ties once everybody caps out
`Save` ranks best runs by days survived with final bank as the tie-break. With a
finite run, every player who ever wins on a given difficulty ties at the cap and
the board becomes a pure bank ranking. That is probably correct and possibly
better, but it was not a decision anyone made — flagging it. A "won / did not
win" flag on the profile would let the board show completions separately.

### ⚪ Still to do in this lane
- **Event tiers and the day ramp.** `Config.EVENTS` rows carry `weight` and
  `minDay`; `Config.FORTUNE_EVENTS` rows carry neither, just a `good` boolean.
  Both need a shared severity tier before Andrew's ramp (no negatives day 1,
  mild only day 2, free range day 3–4, top tier day 5+) can be written, and the
  ramp should key off the same difficulty row as the day cap.
- **Attribution.** Fortune, Events, News and DeskCalls all raise banners that
  are indistinguishable from each other. This is the actual fix for "an event
  fired and I do not know what caused it".
- **The reference doc and office map.**

---

## From Andrew — 2026-09-27 (state of the game)

Raised in conversation, written down here so none of it gets rediscovered. Two
of these are design **decisions** from her, not bugs — they are marked as such.

### 🔴 The desk monitors stopped showing the chart  *(regression, diagnosed)*
`client/TerminalUI.client.luau`. The four `CRT_Screen` SurfaceGuis build fine —
enabled, right face, 59 descendants — but every candle frame sits at
`Size={0,0},{0,0}` and `Visible=false`, and both price labels read `—`.

**It is not the visibility cull.** Measured: camera parked 6 studs directly in
front of a monitor on the correct face and *held there for 90/90 frames* — still
nothing drawn.

The cause is the same race this log already records as fixed for the ticker and
the quota board, which `TerminalUI` never got:

```lua
MarketTick.OnClientEvent:Connect(function(snapshot)
    if not ready then return end      -- <- and `ready` is set ONLY by MarketInit
```

`MarketInit` is fired from `Players.PlayerAdded` in `Main.server.luau:473` (and
from the startup loop at :478), which can land **before** this LocalScript has
connected. When it does, `ready` never becomes true, the tick stream is dropped
on the floor forever, and the monitors are dead for the whole session. When the
race goes the other way the monitors work — which is why this looks intermittent.

Server side is healthy and was checked: `initPayload()` carries 10 assets with
**220 candles each**. Nothing is wrong with the data.

Fix is the one WallDisplays already uses: bootstrap from the continuous
`MarketTick` stream and never depend on catching the one-shot. The only thing
`MarketInit` uniquely carries is per-asset metadata (name/colour), and that is
available from `Config.ASSETS` — which is exactly where WallDisplays reads it.

### 🟠 The money gun is three rectangles
Her words: "it just has to get redone… it's just too wrecked, no, three
rectangles on top of each other. It's not good."

`Services/Interactables.luau`, the `MGN_MoneyGun` block in `_buildTools`. It is
a grip, a body and a hopper — `Defs.SIZE.GUN_*` — and nothing else, and it is
the last of the three toys still on a Parts placeholder. Needs a real model and
a texture. The machinery to drop one in already exists and is proven: the
champagne bottle went from a Parts box to the owner's mesh this pass with no
change to the grip, through `bodyFromModel` + the alias resolver. See the
handoff for the full shape of this job.

### 🟠 The chairs are a bug
`ChairService.server.luau`. Reported, symptom not yet pinned down — needs a repro
before anything is changed. The service unanchors a chair only while someone is
sitting in it, colliding through a single invisible puck at the base with an
`AlignOrientation` holding the up-axis. Most likely suspects in that design are
the hand-off at sit/stand and a chair left unanchored after an occupant leaves
or dies. **Ask her what it actually does wrong before touching it.**

### 🟠 An event fired and nothing said what caused it
"I experienced an event from caused by what I don't know."

This is the real complaint behind "live events need to work better". Events reach
the player as a banner (`UI/Alerts.luau`) and now, for three of them, as a body in
the room (`Services/SetPieces.luau`). What is missing is **attribution and
legibility**: which system fired this (Fortune? Events? News? a desk call someone
answered? somebody rubbing the bull?), whether it is good or bad for the firm,
and how long it lasts. A player who cannot name the cause cannot learn the game.

Three separate pipelines can all put a banner on screen — `Fortune`, `Events`
and `News` — and from the player's seat they are indistinguishable.

### 🟠 There is no map or reference for what has been built
She wants a display map of the office showing what is where — including the SEC
agent and the police officers — plus a written document on **what they actually
do**. Nothing like this exists: `DESIGN.md` describes intent, this file records
bugs, and the set pieces are documented only in their own module header.

### 📐 DECISION — events ramp by day, not from the first bell
Owner's call, 2026-09-27. Day one should not be able to hurt you:

| day | what may fire |
|---|---|
| 1 | no negative events at all |
| 2 | mild negatives only |
| 3–4 | free range, excluding the top tier |
| 5+ | everything, including the highest tier |

`Config.FORTUNE_EVENTS` has no tier or severity field today — `good` is a
boolean and that is the whole of it. This needs a **tier** per event before the
gate can be written. `MARKET_EVENTS` (the `Events.luau` pipeline) needs the same
treatment, since from the player's seat those are the same thing.

### 📐 DECISION — difficulty sets how many days a run lasts
Owner's call, 2026-09-27, exact numbers still open:
- easy — around **5 days**
- the next tier up — around **a week**
- above that — open-ended, "kind of just skill"

Her own note: the scaling should be exponential rather than linear, since there
are only two tiers above easy. `Config.DIFFICULTIES` (Intern / Broker / Shark /
WolfOfWallSt) carries quota and volatility multipliers but **no day cap**, and
the day-tier gate above should key off the same row so difficulty controls both
how long a run is and how violent it is allowed to get.

### 🟡 The bull has no name on its nameplate
`BUL_BullStatue` has a `BUL_Plaque` part that `Interactables` already finds and
uses to show an honest rub count — but the statue itself is unnamed. It is the
centrepiece of the floor and the only thing in the office with a plaque, so it
should be called something.

### ⚪ Sounds need a proper pass  *(parked, her call)*
"We need to work on sounds, but that's not for right now." Four verified Pro
Sound Effects ids went in for the toys this pass; everything else is still a mix
of engine built-ins and a handful of library ids. Parked deliberately.

### ✅ The phone showed the player's own wall clock
Fixed this pass. A phone in a Wall Street game reading 11:47 PM mid-trading-day
breaks the fiction faster than anything else on screen. `Config.PHONE.CLOCK` maps
each phase onto a window of the real market day and `Phone:setClock()` is fed
from `HUD.client.luau` on every `PhaseChanged` **and** on the state push a joiner
gets, so someone arriving mid-day sees the right time rather than sitting on the
opening bell. The lock screen reads `WEDNESDAY · DAY 3` instead of a real date;
day 1 is a Monday and a trading week is five days, so the phone never shows a
market open on a Saturday.

Measured across the phases:

| state | phone reads |
|---|---|
| lobby | 9:00 AM · MONDAY · DAY 1 |
| PREP, 6s left | 9:17 AM |
| TRADING, 300s left | 9:30 AM (opening bell) |
| TRADING, 150s left | 12:45 PM (exactly half the session) |
| TRADING, 1s left | 3:58 PM |
| SETTLEMENT | 4:00 PM |
| SHOP, 40s left | 5:06 PM |
| day 6 | wraps back to MONDAY |

The clock ticks once a second rather than every five: market time runs at ~78x,
and at a five-second cadence the minutes jumped six at a time and read as a
broken clock.

---

## Props, toys and set pieces — 2026-09-27 (finishing pass)

Three half-finished lanes landed together: the owner's uploaded drink props, the
money gun / cigar / champagne effects, the fortune-event set pieces, and the
phone's remaining data wiring. Everything below was measured in a live Studio
playtest, not eyeballed.

### ✅ The champagne bottle was a green box  *(CHAMPAGNE, MONEY_GUN, CIGAR)*
`Services/Interactables.luau`. The server log had been printing
`PLACEHOLDER built from Parts` for all three tools while
`ServerStorage.Props_Drinks` sat there holding real models.

The reason was a naming mismatch, not a missing feature: the resolver hunts
`CHM_Champagne` and `CGR_Cigar`; the art arrived as `CGR_CigarBox`,
`DRK_Bottle_1..5` and `DRK_IceBucket_1..3`. Renaming the uploads would have
worked exactly once — the next import arrives named whatever the next import is
named. So `_findOrBuild` now takes an **alias list** and searches a **list** of
library folders (`PropLibrary`, then `Props_Drinks`), canonical name first so a
hand-placed instance still wins. The resolution report now names the source:

```
CIGAR       CGR_Cigar       built from Parts — lit ember (no cigar mesh uploaded)
CHAMPAGNE   CHM_Champagne   mesh from ServerStorage.Props_Drinks.DRK_Bottle_3 (5 parts)
```

The awkward part of putting a mesh in a Tool is the Handle: a grip is expressed
relative to it, and an imported mesh has whatever origin the artist gave it, so
welding the mesh in directly means re-deriving the grip every time the art
changes. Instead `bodyFromModel` builds an **invisible proxy Handle** at the
bounding-box centre and hangs the mesh parts off it, scaling the whole model to
a target height through `Model:ScaleTo`. The grip value did not have to change
at all when the bottle stopped being a box, and a bottle modelled at 2.65 studs
and one modelled at 1.17 now come out the same size in a hand. `CHM_Neck` and
its `Spout` survive as an invisible proxy, so the cork spawner and the client
effect did not change either. Measured: 7 parts, visible extent
0.33 x **1.34** x 0.43 — the target height exactly.

Still Parts, on purpose: the **money gun** (no mesh has been uploaded) and the
**cigar** (the upload is a humidor, not a cigar — a 0.6-stud brown cylinder
reads fine and a mesh would be wasted on it).

### ✅ The bills flew badly because two thirds of the spin was hiding them
`client/Interact.client.luau`. A bill is `0.78 x 0.02 x 0.30`, so its printed
faces are its own top and bottom and its flat normal is its **local Y axis**.
The old code gave every bill a uniformly random birth orientation and a
uniformly random spin about all three axes. A bill rotating about its own Y is a
0.02-stud sliver for the entire rotation — invisible. Roughly a third of the
spin budget was being spent making bills disappear, and the random birth
orientation meant a burst left the muzzle as unrelated specks instead of as a
stack coming apart.

Bills (`cardLike` pools) now start **broadside** — flat, random yaw, slight
tilt — and tumble mainly about their long axis, with the yaw rate deliberately
the smallest of the three because it is the axis that hides the face.

The burst was a cube of jitter added to the aim vector, which is a clump. It is
now a **fan**: a frame is built from the aim direction, the shot's bills are laid
evenly across an arc (evenly *first*, then jittered — that ordering is what makes
it read as a fan at all), every one is lifted so the sheet arcs up and rains back
down, and the speeds vary 0.76–1.22x so the sheet stretches instead of travelling
as a wall.

Measured over 1.0s of continuous fire: **24 bills in flight, spray radius 11.05
studs, 8% edge-on to the camera.** Uniformly random orientation puts that last
figure at 15% by construction — and worse, makes every bill pass through edge-on
several times a second rather than a fixed few sitting there.

Two smaller things in the same file:
- **Airborne bills used to vanish on their last frame.** At the gun's fire rate
  the 220-bill pool recycles long before a bill has landed, so that blink was
  happening constantly and in mid-air. Everything now fades over its last 0.7s.
- **`Defs.SIZE.BILL` was 2.25:1**; the uploaded Broke Buck artwork is 2.6:1 and
  was being squashed onto it. Now `0.78 x 0.02 x 0.30`.

### ✅ Every toy sounded like a UI click
The money gun played `switch.wav` at pitch 1.5 and the champagne played
`action_jump.mp3`. Four Pro Sound Effects ids are now in `InteractDefs.SOUNDS`,
all four verified loading in this place with their measured lengths recorded next
to them, because a dead id is silent and silence reads as "not implemented"
rather than as a bug:

| use | id | sample | len |
|---|---|---|---|
| money gun, per shot | `9113044829` | Aerosol Spray 11 | 0.34s |
| money gun paper layer / cigar exhale | `9113044461` | Aerosol Spray 7 | 0.46s |
| cork | `9119210557` | Sliding Tube Doinks 28 | 0.66s |
| fizz | `9113045715` | Aerosol Spray Can 4 | 2.34s |

The gun fires ~8 times a second, so the pneumatic pfft rides at volume 0.22 (a
whirr, not a machine gun) with the paper layer throttled to 0.24s on top. That
throttle is where the "money" in the sound actually is.

### ✅ Champagne and cigar were one emitter each, which is why neither read
A pop and a puff are both **two-part** events: a short violent burst, then a slow
thing that hangs around afterwards. One emitter can only be one of those.

- **Champagne** now runs three layers on the same `Spout`: the pop (rate x8,
  speed 30–52, spread 36, for 0.22s — everything under pressure leaving at
  once), the pour behind it (narrow, for the full spray), and a slow wide mist
  that makes it look wet rather than like sparks. Cork sound first, fizz a beat
  behind it, in that order.
- **Cigar** is genuinely lit now rather than orange-tinted: the ember is
  **Neon** with a small warm `PointLight` on it, so drawing on one throws colour
  onto the hand. Both are *tweened* back rather than snapped, because an ember
  cooling instantly is the tell that it was never lit. Two emitters: a tight
  dense draw at the tip, and a slow wide exhale that lingers. Plus a band and an
  ash ring, because a cigar without a band is a brown stick.

Measured live: champagne **3 emitters + 1 cork + both sounds playing**; cigar
**2 emitters, ember Material=Neon, PointLight brightness 2.2**.

### ✅ The humidor and the ice bucket are on the boss's desk
`BrokeStreet_Map.Furnishings`. `CGR_CigarBox` at x −37.1 and `CHM_IceBucket`
(bucket + `DRK_Bottle_3` leaning out of it at 15°) at x −42.8, both z 34.0 in the
bank room. Placed against a **raycast**, not by eye: the desk top is y=**3.200**
(the bounding box says 3.28, which is a lip elsewhere on the desk, not the
surface), and the two clear bands are x −43.4..−42.0 and x −37.9..−36.2, between
the briefcase, the cash counter and the watch box. The bottle sits on the ice at
y=3.951, also measured rather than assumed. Overlap-checked against every other
Model in Furnishings: clean.

**Decision, flag it if you disagree:** these are **set dressing**, not
interactables. The cigar and the bottle are already in everybody's backpack, so a
prompt saying "take a cigar" you already have is noise. Making them "take one
from the humidor" stations is a `_setupBar()` and two prompt entries if you want
it — see ⚪ below.

### ✅ Fortune events have bodies now — SEC agent, two officers, a TV broadcast
`Services/SetPieces.luau` was written but wired to nothing: it needed five things
that did not exist. All five are small and **additive**, and nothing in here can
take the market down — the whole module is behind a guarded require in Main, the
same as Interactables.

- `Fortune:onEvent(fn)` — every announcement now leaves through one
  `_announce()` that fires the remote *and* fans out to listeners, so a listener
  gets the **exact payload the clients get** and cannot drift out of step with
  the banner.
- `News:onPost(fn)` — listeners get the **server** record, signal flag and all.
  That is deliberately a server-side listener list rather than a second remote:
  SetPieces has to *see* `signal` in order to decide, deliberately, not to leak
  it (it airs a noise post at exactly the rate it airs a signal post).
- `ArrestStaging:borrowDoors(open)` — the lift doors, silently, and **only while
  no arrest is running**. The ding stays reserved for arrests (DESIGN_SYSTEM §6)
  and an arrest always wins.
- `Remotes.SetPiece` and a `Config.SET_PIECES` block (appended at the end, the
  only change to Config).
- `client/UI/Broadcast.luau` — one overlay per TV, built with the TV rather than
  on demand, because a ViewportFrame that clones its set the first time it is
  needed drops frames at exactly the moment everyone looks up.

Three rigs built in Studio under `ServerStorage.SetPieces`:

| rig | height | note |
|---|---|---|
| `SEC_Agent` | 6.95 | grey suit, lanyard, clipboard, no threat — the dread is that he is writing things down |
| `SET_Officer` | 7.16 | navy uniform, peaked cap, badge, duty belt, **no weapon** (PG-13) |
| `BROADCAST_Set` | 14.40 | podium, backdrop, mics, and a figure |

`HumanoidDescription.HeightScale` does **not** apply in Edit mode — the rigs came
out at the default 5.18 and had to go through `Model:ScaleTo`, which does scale
the Motor6D and weld offsets correctly.

The broadcast figure is a suit, a gold tie, grey hair and a **blank head** — no
face, no crest, no wording on the seal. It reads as "a politician at a podium"
and as nobody in particular, which is the only version of that joke worth
shipping. It is a real 3D set in a ViewportFrame rather than flat Frames, because
a podium built out of Frames looks exactly like a podium built out of Frames, and
the camera comes from the model's own `CamRig` part so the shot can be re-aimed
in Studio without touching code.

Measured live:
- SEC agent spawns from the lift and walks (`state=Running`, WalkSpeed 8); the
  doors open to a 6.825 gap and return to 2.625.
- Both officers arrive and reach reception (−2.23, 41.39) and (3.69, 41.25)
  against targets of (−2.6, 40.5) and (4.0, 40.5), with the second officer's skin
  tone varied off the shared template.
- **Ringing the bell mid-scene leaves 0 actors standing and the doors closed.**
- **An event fired outside TRADING stages nothing.**
- The TV cuts over, the lower third reads `DONNY J. TRAMP   @DonnyJTramp` above
  the post, and the figure bobs 0.0397 studs in 0.6s — present, not distracting.

### ✅ The phone's MARKET and CALLS apps had no data behind them
`client/HUD.client.luau`. The phone was rebuilt with four apps but only NEWS was
being fed. `MarketInit` and `MarketTick` now reach `phone:marketInit/marketTick`
(the terminal has its own connections, so these are the phone's alone and the
phone throws the samples away unless somebody is looking at that app), and an
incoming `PhoneCall` is logged with `phone:logCall` **on arrival** rather than on
resolution — so a call the player let time out still appears, which is the one
they most want to look back at.

Measured in the running client: **10 assets priced, 10 with sparkline samples, 10
of 10 rows drawing a line.** 12 GuiButtons on the phone (so `Sfx.autoAttach`
picks every one of them up) and **0 labels under 14px** across 68 text objects.

### ✅ Ambiguous-syntax error that took the whole server down
`Main.server.luau`. Three listener bodies started with `(setPieces :: any):...`
directly after a `)`, which Luau rejects. The server never finished loading and
the only visible symptom was `Infinite yield on ReplicatedStorage.Remotes` on the
client — a long way from the cause. Held as a plain local now.

---

### ⚪ The office rigs are 11% taller than the players
Measured this pass: a live player character is **6.27 studs** with HipHeight
2.445. `COP_Officer` was built at 6.95 against a note saying the player is 6.60,
and the two new rigs were matched to the cop for consistency. Nobody looks wrong
— a police officer reading slightly tall is fine — but the 6.60 figure in
`ArrestStaging`'s comment is not what the game actually spawns. Changing it is a
decision about the existing cop too, so it is logged rather than done.

### ⚪ The humidor and the ice bucket could be "take one" stations
As above: a `_setupBar()` resolving `CGR_CigarBox` and `CHM_IceBucket`, two
entries in `InteractDefs.PROMPTS`, and `_cigar` / `_champagne` equipping the tool
when the player is not already holding it. Roughly 40 lines. Deliberately not
done this pass — it adds a new interaction surface to answer a request that was
about the models and the effects.

### ⚪ `borrowDoors` refusing during an arrest is reasoned, not exercised
Three lines, and it reads correctly, but no test staged a visitor and an arrest
at the same time. If a visitor is ever seen walking through closed lift doors,
this is the first place to look.

### 🟡 The place has unsaved geometry
The three rigs in `ServerStorage.SetPieces` and the two props on the boss's desk
were built through the Studio MCP in Edit mode and are **not saved**. They
survive a playtest but not a Studio restart. Save the place.

---

## Fixed

### ✅ 100x on the whole Bank was a free option (50k → 281k in two seconds)
Losses were capped at the stake while gains were not. Now (Config RISK block):
position limit stake×leverage ≤ 10× Bank; spread + size slippage paid in and
out, and open positions are marked at the exit price; a liquidation loses the
whole stake and a gap can take up to 1.5× the stake (overshoot from the Bank).
The order ticket greys out stakes over the limit and says why.

### ✅ Candles looked like "little Lego bricks"
NOISE_SIGMA 0.002 → 0.006, SENTIMENT_GAIN 0.20 → 0.45: a Broker candle is now
~1/20 of the chart height (was ~1/45), runs ~7, spikes ~5×, the SMA still
travels ~55% of the chart.

### ✅ Sounds: hover missing, phone silent, one money sound, bad notification
Sfx.autoAttach(PlayerGui) wires hover+click onto every GuiButton anywhere
(phone included). Hover = Roblox official UI Hover 01 (the old game's hover was
in a Sounds module that was not exported). Wins/losses play in tiers by |net|
as a fraction of today's quota (Config.MONEY_SOUND_TIERS). News uses Roblox's
official notification. Market/fortune events sound once, on landing.

### ✅ Chart showed 150s of noise instead of the day's shape
Now 100 candles of 3s — the whole 300s day — plus TREND PHASES in MarketModel:
a named market-wide phase (EXPANSION / SELL-OFF / CHOP, shown in the terminal
header) and a private trend per asset, 45-110s each, nudging fair value.
Measured with MarketSweep: the 20-candle average now travels ~31-45 median
candles across the window (was ~17; RSE2 estimated ~40), spike ~7x, no
cycles. A 20-minute pull back toward each asset's configured price keeps
long runs sane (10 Broker days: worst +59%, was +241%). Plot 170 → 200px.

### ✅ Leaderboard rows all showed $0
Server sent `cash`, menu read `value`. Rows now carry `value`/`detail`/`kind`.

### ✅ Solo and group shared one leaderboard
Owner's call: quota does not scale with party size, so the boards split
instead. SOLO / GROUP tabs rank best run (days survived, bank breaks ties,
packed into one OrderedDataStore integer); LIFETIME CASH stays as the
all-modes board. New stores BrokeStreetBestSolo_v1 / BrokeStreetBestGroup_v1.

### ✅ Charts went flat, flat, flat, then spiked
Playtest 2026-09-27, second pass. Measured over 30-candle windows (what the
terminal shows): the biggest candle was ~20x the median one and a third of
candles were near-flat. Cause, found by switching forces off one at a time:
**level memory** — defending a level pinned price flat, breaking it released a
wall of flow into one candle. LEVEL_DEFEND 0.34→0.10, LEVEL_BREAK 0.48→0.05,
LIQUIDITY_FADE 1.0→0.5, NOISE_SIGMA 0.0010→0.0024, and headlines and bursts are
now absorbed over 14s / 5s instead of in one step, so news reads as a wave.
Now ~6x (real charts ~4-6x), ~19% flat, no cycles. `src/server/Dev/MarketSweep.luau`
measures all of this WITH the news feed simulated — the first retune measured
the model without news and looked fine on paper.

### ✅ HUD said DAY 1 / QUOTA MET through the whole shop break
In SHOP the bar now reads SHOP · DAY n CLOSED · NEXT DAY IN, no quota row.

### ✅ Chart had no surface of its own
The plot, volume strip and price axis sit on a darker well (6,11,22) inside
the navy panel, the way RSE2 does it.

### ✅ The new market model was a 40-second pendulum
The force-based MarketModel shipped with momentum loop gain above one: every
asset swung ±10% on a regular ~40s cycle (lag-8 autocorrelation +0.5), with
excitement pinned at max. Measured with `src/server/Dev/MarketSweep.luau` and retuned:
momentum 0.46→0.15, liquidity fade 2.6→1.0, the book and excitement now read
flow only (the 6 Hz noise alone was reading as 3x normal speed), and fair value
itself random-walks (`FAIR_WANDER`) so a day can actually trend. Now: no cycle
(ac8 ≈ 0), random-walk-like runs (~6 candles), day range ~8.5% Intern → ~12.8%
Wolf, and difficulty changes the feel (Intern candles follow through, Wolf
chops). Wolf/Shark volatilityMult trimmed 1.6/1.3 → 1.3/1.15 to keep ranges
near the old 4–12% balance.

### ✅ Menu, HUD and terminal text too small to read
Menu canvas 900→760 logical px and small type roles bumped (min 10px → 14.4px);
the lobby status line is now a white banner with a coloured bar instead of an
11px grey caption. HUD captions 11–13px → 16–18px. Terminal: chart meta row
restacked (was 7px), REF_H 900→800, order column given full height (stake and
leverage were 10px, now 19px), rail rows 30→38.

### ✅ The entire UI was rendering at 8px
`src/client/UI/Theme.luau`. Setting `TextWrapped = false` **after**
`TextScaled = true` silently clears `TextScaled` — Roblox treats the pair as
coupled. `Theme.text` and `Theme.button` did exactly that, so every short label
in the game fell back to the raw `TextSize`, and this place's default is **8**.

That single line is the literal cause of *"the bottom twenty-five percent of it,
I don't really know what's going on"* — the positions table was rendering at 8px.
It also explains a good part of "it looks basic in AI": nothing had any
typographic hierarchy because nothing was being scaled.

Fixed by reordering, with short labels held to one line by a size cap
(`Theme.maxSize`) rather than by fighting the property. The fix propagates to
Menu, Phone, HUDPanel and Alerts. Verified live: **125 visible labels, all
scaled, rendering 10–56px (median 22)**, zero at or below 9px.

### ✅ The desk monitors were always one candle stale
`src/client/TerminalUI.client.luau` took `count` history candles *plus* the live
working candle, then only ever drew `count` — so the live candle, the only one
that moves, was the one dropped, while still counting toward the hi/lo scale.
The in-world charts had been a candle behind since they were written.

### ✅ `difficulty.volatilityMult` was dead config
Nothing read it. Every difficulty tier declared a volatility multiplier and the
market ignored all four. Now folded into the noise terms **and** the day-range
ceiling, kept deliberately separate from `patternClarity` so difficulty controls
violence and deception independently (DESIGN.md §4).

### ✅ Lag could not be reproduced — but the waste was real
Measured in a live play session: client frame time **16.67ms locked at 60 FPS**,
p99 20.5ms, zero frames over 25ms in 20 seconds, ~14ms of headroom at every
viewpoint on the floor. All four desk monitors cost ~0.03ms/frame; all wall
displays ~0.34ms.

What the numbers *did* indict was write volume: **4,259 property writes/sec**,
84% of it from five ticker boards that had **no visibility test at all** —
`MaxDistance` culls the render, not the script, so they scrolled and re-lettered
whether behind you or 90 studs away. `TerminalUI` distance-culled but never
checked *facing*, so monitors pointing away (face·toCamera −0.98) still took full
redraws. Also: `.Text` on a `TextScaled` label is not one write — it re-solves
glyph layout, roughly an **8× multiplier**.

Now **327–1,451 writes/sec depending on where you stand — a 66–92% reduction.**
If lag is still visible, it is not in these files; see the MenuController note
above.

### ✅ Jail has no way in or out  *(was ⚪ Open)*
`HeatService` now exists, and `ArrestStaging` teleports the arrested player to
`JailSpawn` and returns them afterwards — verified end to end: released 0.00
studs from where they were taken.

### ✅ Bathroom stall is an L, not a cubicle  *(was ⚪ Open — stale)*
No longer true. The placed `BTH_BathroomSet` has **three** proper stalls
(three `BTH_StallPanel`, three `BTH_StallDoor`, toilets at z≈44.73). A fourth
complete toilet sits against the opposite wall with no partition — that one is
logged separately above as a decision, not a bug.

### ✅ The menu camera never locked
`enterMenu()` runs as `MenuController` loads, which is before the character
spawns. When one does, Roblox's default camera module attaches to the new
Humanoid and resets `CameraType` to `Custom`, silently undoing the Scriptable
lock. The menu showed the office over the player's shoulder instead of the
art-directed `MenuCamera` shot, and nothing errored. `CharacterAdded` now
re-locks the camera as well as re-freezing the character. Re-locking is safe:
`releaseCamera()` already refuses to restore `Scriptable` as a saved type.

### ✅ Party crashed on every disconnect
`_playerGone` referenced `self.soloLaunched`, which is never created — a
leftover from renaming that field to `lastSolo`. It threw on the function's
first line, so the `leave()` call below it never ran: every disconnect left a
ghost member in the lobby record, and a host leaving never triggered promotion
or lobby close, so the lobby could never start.

### ✅ News moves left no trace at all
Measured: a requested +3.00% peaked at +1.69% and was back to **+0.00% within 60
seconds**. The shock channel decayed and `MEAN_REVERT` dragged the price all the
way home — the pipeline blew up and oil closed unchanged. `applyShock` now moves
the asset's *anchor* by `Config.SHOCK_PERMANENCE` as well as poking the price,
so reversion pulls toward the new fair value. It now rises to ~90% of the
requested move and settles on ~60% of it. Table in `DESIGN.md` §4.

### ✅ The jail cell did not contain anybody
`JAI_JailCell` only had bars on its **north** face (z=4.27, x 206.0–216.0).
East, west and south were open floor, so a jailed player could simply walk
around the end of the bars. Added `CellWall_W` / `CellWall_E` / `CellWall_S`
sized off the bars' own extents (x 206.01–216.01, z −5.20–4.27, height 9.28,
matching the bars) in the room's existing concrete. That height is above a
default jump, and `ArrestStaging` zeroes JumpPower while jailed anyway.

### ✅ JailSpawn was inside the bench
`JailSpawn` sat at (211, 0.5, −3), overlapping `JAI_BenchFrame`,
`JAI_BenchSlats` and the wall sign — a player teleported there would have been
shoved out or wedged. Moved to (209.5, 0.5, 0.5), which probes clear. Left
`Enabled = false` so nobody ever respawns into the cell by accident.

### ✅ Elevator doors do not open  *(was ⚪ Open)*
`ELV_DoorL` / `ELV_DoorR` now animate, driven by
`src/server/Services/ArrestStaging.luau`. Two things measured rather than
guessed, both of which would have shipped broken:
- **Slide distance is exactly 2.10 studs.** `ELV_Frame` spans x −3.956…5.344
  and the left leaf's closed right edge is 3.244, so anything larger pokes the
  leaf out through the wall. 2.10 still clears a 4.35-stud opening.
- **There is no open volume behind the doors.** `ELV_Shaft` is a solid backdrop
  mesh at z 49.1–49.85, so spawning the officer "in the shaft" buried him in
  geometry. He now appears at z=47.0, the first clear spot in front of the door
  line, so he reads as stepping out of the lift.

### ✅ Nothing existed to arrest you
Built `ServerStorage.COP_Officer`: a plain R6 rig with a Humanoid so he can
`MoveTo` across the floor. Scaled to 6.95 studs — a default R6 rig is 5.33 and
would have read as a short man in a hat next to the 6.60-stud player. Navy
uniform, brass badge, handcuffs and no weapon (PG-13).

### ✅ E did not close the terminal
The ProximityPrompt owns the E key. A plain `InputBegan` listener fought it and
lost, so E opened the terminal and then did nothing. Closing is now bound through
`ContextActionService:BindActionAtPriority` at High priority, **and the prompts
are disabled while the terminal is open** so E cannot re-trigger the prompt
underneath the UI. Escape and an on-screen CLOSE button also work.

### ✅ Only Bitcoin was selectable
Each asset row's invisible hit button was created BEFORE its labels, so the
labels rendered over it and swallowed the click on every row but the first. The
hit target is now created last with `ZIndex = 8`. Verified: all 5 rows have a
368x40 hit target above the labels.

### ✅ Order panel overlapped the positions table
The order panel ran y 0.50–0.80 while positions started at 0.745, which is why
"OPEN PROFIT" was clipped. Panels are now measured and verified non-overlapping
(header / chart / rail / order / positions, 0 overlaps).

### ✅ Terminal looked unfinished
No rounded corners, no hover or press feedback, leverage hidden behind a cycle
button, stake selectable beyond the bank. Now: 32 `UICorner`s, hover and press
tweens on every button, leverage as a visible chip row (x1…x100), stake clamped
to the largest affordable step with a MAX readout, and an open animation.

### ✅ Ticker and quota board text rendered hairline
`Code` is a thin monospace and at LED size it nearly vanished. Every LED glyph
now carries a `UIStroke` in its own colour, which thickens the strokes without
changing the letterforms. Also fewer assets per ticker segment
(`CELL_FRAC` 0.42 → 0.56) and taller labels (0.58 → 0.70 of panel height).

### ✅ Market volatility dial did nothing
The shared market factor used a hardcoded `0.0009` that did **not** scale with
`Config.VOLATILITY_SCALE`. At low scale it was ~6x larger than any asset's own
volatility, so it drove the entire market and the dial had no effect — lowering
the scale actually made ranges *bigger*. Now scales with the dial. Day ranges
went from 30–66% to 3–6%, which is what reference frame 05 shows.

### ✅ Prices drifted 50% before the game started
A 72-candle warm-up with weak mean reversion let BTC wander from 1015 to 504,
making every configured start price meaningless. Warm-up cut to 30 candles and
`MEAN_REVERT` raised 0.0016 → 0.010. Worst drift is now ~4%.

### ✅ Quota board rendered black
The SurfaceGui face picker chose by direction only. The imported meshes carry a
baked rotation, so a screen's large flat face is often `Top` or `Right` in
part-local terms — it put the GUI on a 0.1-stud edge. Now picks by **largest
outward-facing area**.

### ✅ Ticker and quota board came up empty
Both subscribed to `MarketInit`, which the server fires from `PlayerAdded` —
before those LocalScripts have connected. They now bootstrap from the continuous
`MarketTick` stream instead of depending on catching a one-shot.

### ✅ TerminalUI found zero screens
`Workspace.StreamingEnabled` was true, so the desks had not streamed in when the
startup scan ran. Streaming is off — one room with four players gains nothing
from it and it breaks startup scans.

### ✅ Props imported lying on their backs
`Model.WorldPivot` is slaved to `PrimaryPart` when one is set, and the imported
MeshParts each carry a baked -90° X rotation, so `PivotTo` snapped every model to
that rotation. Fix: leave `PrimaryPart` nil.

### ✅ Colour pass coloured nothing
`require()` caches by ModuleScript identity. The session had already required an
older `PropColors`, so the updated one never loaded. Clone the module to force
re-evaluation.

### ✅ Inverted normals would have shipped silently
A prop built with negative depth had flipped winding — it renders inside-out in
Roblox, but Eevee has backface culling off so the *preview looked fine*.
`bs.build()` now prints `NEGSCALE` for any negative-determinant object. All 34
props audited clean.

### ✅ Shop carpet z-fighting with the floor
Carpet sat at exactly y=0.00, coplanar with the floor top. Raised to 0.06.
