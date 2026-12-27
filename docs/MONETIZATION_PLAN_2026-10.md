# MONETIZATION PLAN — October 2026

Research and a ranked plan. **Nothing in here is built and no game code was
touched.** It extends `docs/notes/MONETIZATION_PROPOSAL.md` (2026-09-27) and
`docs/notes/MONETIZATION_SETUP.md` (2026-10-02). Andrew picks; a later lane builds.

Rows marked **[HER CALL]** need her decision before anyone builds them.

> **BUILD STATUS — M1, 2026-10-05** (written + lune-checked; Studio not run;
> ISSUES "M1: things people buy"; owner setup in `docs/notes/MONETIZATION_SETUP.md` §6).
> All new rows are `id = 0`.
>
> | item | status |
> |---|---|
> | #1 MAKE IT RAIN (99) | **BUILT** — `Services/MoneyMoments`, `FX.MONEY_RAIN` |
> | #2 Signing Bonus as starter pack | **PARTLY** — first in the shop (Q2), the one-time card (Q6), note fixed (Q4). Price 49 (her decision, 2026-10-06; MONETIZATION_SETUP §0) |
> | #3 THE BAND (149) | **BUILT** — `SetPieces:chimpBand`, no freeze |
> | #4 A Round, sold where people are | **BUILT** — desk shop FOR THE FLOOR + the leaving do card. THE GOOD STUFF not built [HER CALL] |
> | #5 RING THE BELL (49) | **BUILT** — the stand is built FROM CODE at boot (no Studio geometry); placeholder sound "ding" |
> | #6 Roblox Plus | not built [HER CALL] |
> | #7 THE EXECUTIVE PACKAGE (699, now 179) | **BUILT** — `includes`; shown only to owners of ≤1 pass. Price 179 (2026-10-06; MONETIZATION_SETUP §0) |
> | #8 gifting | not built [HER CALL] |
> | #9 THE COSTUME PARTY | not built [HER CALL] |
> | #10 THE DESK MOVES (99) | **BUILT** — slow clap, SELL (phone to the ear), the desk lean, finger guns |
> | Q1 live prices | **BUILT** — `shared/RobuxPrice`; regional pricing can be switched on |
> | Q2 shop order | **BUILT** — `Config.ROBUX_SHOP_ORDER` |
> | Q3 Gold Flex compliance | **BUILT** — the pass lends the money gun (option 1) |
> | Q4 Signing Bonus note | **BUILT** |
> | Q5 Round in SHOP / leaving do | **BUILT** (= #4) |
> | Q6 first-purchase card | **BUILT** — once ever (`settings.offerSeen`), not once per session |
> | Q7 buyer sting + floor banner | already there (`PURCHASE_OK`); the moments add the banner |

---

## 0. Where the store stands (measured in the repo, 2026-10-05)

| | state |
|---|---|
| Passes | Floor Boss 299, Wardrobe 199, Gold Flex 149, Chant 149, Loadout 99, Signing Bonus bundle 149. **All deliver** (`Config.PURCHASES.DELIVERS`), **all `id = 0`** |
| Dev products | Snack 25, Round 75. Sold only at the vending machine (F), menu says ON THE FLOOR |
| Cash tier | 53 Cash items: 8 originals, 19 desk/shelf/floor/worn, **17 stunts** (15k–60k Cash), 2 flex wearables |
| Plumbing | `Services/Purchases.luau`: one idempotent `ProcessReceipt`, cached `UserOwnsGamePassAsync`. Pass perks are never written into the profile, so a refunded pass leaves nothing behind |
| Boot asserts | Every row states what it gives · no row sells Cash or a multiplier · a dev product may not carry permanent `contents` · every row has a DELIVERS entry |
| Leaderboard | `Save.luau:1349` ranks **`stats.lifetimeCash`** (Solo and Group boards) — this matters for §3 |
| Audience | `MAX_PLAYERS = 4`. A floor is you and at most three colleagues. The menu is a full-screen GUI, so there is no lobby crowd to show off to |

---

## 1. What the research says (short)

### 1.1 How comparable games sell

- **RSE2 (Roblox Stock Exchange 2)** — the direct competitor. 4.8M visits, ~1k
  concurrent, 35-player servers. 12 passes from 39 to 299 R$ plus an **All
  Gamepasses Bundle at 999 R$**. Almost all of them are *functional*: Max
  Leverage (149, "up to 50x leverage at any level"), Insider (299, "early
  alerts before news hits"), Overnight Desk (199, offline market for 24h), VIP
  (229, "2x XP, 2x daily rewards, VIP badge, 1 free Sim Day per day"),
  Indicator Pro, Order Flow, Watchlist Pro (49). It is a single-player idle
  empire, so selling advantage costs it nothing socially. **We cannot copy
  this**: in a 4-player co-op with one shared Bank, Max Leverage and Insider
  are exactly the "Robux touches the market" line, and they would also put
  Robux next to a chance-driven stake (§3). What we *can* take: the cheap
  entry price (39–49), and the everything-bundle.
- **Dress to Impress** (social / fashion): VIP 799 permanent or 399 monthly,
  2x Money 399, Custom Makeup 349, Run Faster 149, Item Limit 129. Expression
  passes at 129–349 sell in a social game.
- **Brookhaven** (roleplay): VIP pass 999.
- **Baddies** (flex roleplay): sells a **money gun** pass and a seasonal
  **Halloween Pass at 799 R$** (35 levels). The closest tonal neighbour to our
  flex stunts.
- **Steal a Brainrot**: **Server Luck** — one player pays (249, then 999) and
  the *whole server* benefits, with the buyer seen doing it. Proof that
  "pay for everyone" sells at 249+. (Ours must be cosmetic: a luck boost is a
  probability modifier and falls under paid-random-item disclosure rules.)
- **PLS DONATE**: an entire top-earning game built on paying *to be seen
  paying*. Donation boards with buyer names are a standard DevForum pattern.
- **"Global nuke" products** are a common DevForum pattern: a dev product
  that fires a server-wide (or cross-server via MessagingService) event with
  the buyer's name on it.

### 1.2 What players buy and what they resent

- Resented: pay-to-win, items that frustrate non-payers on purpose, fake
  urgency, discounts that are always on, "limited" items that are not
  (University of Sydney study of 15 top-earning games, Oct 2025–Feb 2026,
  found 14 misleading practices including timed false reference pricing).
- Accepted and bought: cosmetics, emotes, VIP status, bundles, and **things
  everyone sees** (boomboxes, donation boards, server-wide moments).
- Conversion benchmarks (third-party): median 1–3% of players ever pay; a
  low first-purchase price (30–80 R$, or a ~49 R$ starter pack shown *after*
  the tutorial, not during it) is the biggest lever on payer rate. Once a
  player has paid once, they pay again.

### 1.3 The platform changed in 2025–2026 (the old proposal predates this)

- **Premium Payouts no longer exist.** Engagement-Based Payouts were replaced
  on **24 July 2025** by **Creator Rewards**: 5 R$ per day for each *Active
  Spender* who spends 10+ minutes in the game **and** it is one of their
  first three games that day; plus **Audience Expansion**, an extra 35% on
  purchases by new or 60-day-lapsed users in their first two months.
  "Premium Payouts tuning" now means: be a daily habit, keep sessions over
  10 minutes, and make the first purchase easy for new players.
- **Roblox Plus replaced Premium on 30 April 2026** ($4.99/month). Subscribers
  get 10–20% off in-game purchases (**Roblox pays the discount**, creator
  earnings unchanged) and **free paid private servers**. Creators earn
  **250 R$/month for 3 months (750 R$) per subscriber who signs up through
  `PromptRobloxSubscriptionPurchase` in their game**, and up to **100 R$ per
  Plus subscriber** who spends 60+ minutes a month in the game's paid private
  server (if it is in their top five). The docs explicitly allow perks for
  subscribers (`HasRobloxSubscription`).
- **Regional pricing**: passes since April 2025, **developer products since
  1 October 2025**. Opt-in per item; discounts up to 70% in lower-income
  regions; +26% paying users on average. Requires that the game **reads
  prices from `MarketplaceService`** rather than hard-coding them, and games
  with **gifting** must use the User Price Level API first.
- **Cross-game dev product sales were disabled 30 May 2026.** Not a problem
  for us: both places are one experience (universe 10768166472).
- **Experience subscriptions**: Robux price ≥ 49 R$/month, or local currency
  $2.99–$14.99 (local currency needs ID or phone verification). Max 50.
- **Rewarded video ads**: 100K+ average DAU and 13+ viewers only. Not
  reachable yet.
- **In-experience avatar (UGC) sales**: since 14 July 2026 the experience
  owner gets 40% and the item creator 30% (70% if you are both). Publishing
  needs age verification plus Plus or Premium.

---

## 2. Policy constraints that apply to us

| rule | source | what it means here |
|---|---|---|
| **No simulated gambling** with "real money, Robux, or in-game items of value" | Community Standards | Robux → anything that can be staked in the market is out: Bank, leverage, tips, quota. Our two-currency split already enforces it |
| A trading sim is not gambling, but **"you're expected not to allow players to purchase currency that will be used in the stock market"** | DevForum guidance (not official, but how moderators read it) | Same line. Cash is never staked, so Cash is safe; Bank is not |
| **Paid random items**: list every outcome with % odds summing to 100; luck/odds boosts count; `PolicyService.ArePaidRandomItemsRestricted` per player; Brazil requires 18+ | creator docs | We sell **nothing random** (asserted at boot). Keep it that way: no paid moment may change desk-call `GOOD_CHANCE`, event odds, or EventDirector rolls |
| A purchase must **deliver what it says**; removing functionality from buyers without notice is a violation | Community Standards | See quick win Q3: **Gold Flex delivers nothing to a buyer who does not own the Cash money gun** once ownership is enforced |
| Discounts must be **genuine**; "limited" must be really limited | Roblox guidance as cited by the USyd study | No permanent "SALE", no fake timers. Seasonal items name their real end date |
| Social hangouts: 16+ without private spaces, ID-verified 18+ with them | content maturity | We are a game, not a hangout. Do not add private rooms as a paid perk |
| Subscriptions in local currency, UGC publishing | creator docs | Need her ID verification. Robux-priced subscriptions do not |
| Robux transfers | Plus | 18+ or parental approval; 10–500 R$. Not for us |

---

## 3. THE CASH MULTIPLIER — the verdict

**Roblox policy allows it.** A fixed, stated "2x Cash" pass is not a paid
random item (it does not change any odds), and it is not gambling *as long as
the currency it multiplies can never be staked*. RSE2 itself sells "2x XP,
2x daily rewards". DevForum answers on pay-to-win passes say the same: "not
against the Roblox terms of service", with the objection being design.

**What is NOT allowed, and stays out regardless:**

- selling Cash or a multiplier on it **if Cash can ever reach the Bank**,
  leverage, tips or quota (that is buying currency used in a simulated
  market = the simulated-gambling line);
- any **luck / odds boost** (better desk calls, better fortune events) without
  full odds disclosure and the PolicyService gate. Don't do it at all;
- a multiplier whose size is **not stated exactly before purchase**.

**Why we still should not ship it (her decision stands):**

1. **It buys leaderboard rank.** The Solo/Group boards rank
   `lifetimeCash` (`Save.luau:1349`). A 2x pass is Robux bought straight onto
   the public board. That is the real pay-to-win, and the thing players notice.
2. **The overflow half multiplies a market outcome.** `CASH_OVERFLOW_RATE`
   pays 4% of how far the market let you beat quota. Multiplying that is
   allowed, but it is "Robux scales a chance-driven market result" — the
   closest we would come to the gambling line, in a genre moderators already
   look at twice.
3. Andrew's own reason: *"that kind of ruins the point of the game."*

**If it is ever wanted** [HER CALL]: multiply `CASH_PER_DAY` only (the flat
2,500 for surviving a day), state it as "+2,500 Cash for every day you
survive", and **rank the leaderboard on a stat the pass does not touch**
(days survived, best overflow). The boot assert in `Config.luau:2825` must be
deliberately edited to allow it.

---

## 4. THE RANKED PLAN — top 10

Ranked by (likely revenue × fit with the game) ÷ effort. Prices are starting
points on the usual Roblox ladder (25 / 49 / 75 / 99 / 149 / 199 / 299).

All server-wide moments share one set of rules, written once:

- **cosmetic only** — no price, Bank, Heat, quota, event or call odds move;
- **never freezes trading** (unlike the NOISE_COPS curse) and never covers
  the terminal for more than a banner's height;
- **one at a time**: a queue, a minimum gap (start at 45 s), nothing in the
  last 15 s before a bell, torn down at the bell like every stunt;
- the buyer's **DisplayName** on the PA banner, keyed on `Player.Name`;
- the description says exactly what happens. Nothing is random;
- every new sound gets a trim knob and goes to her for feedback (sound loop).

---

### 1. MAKE IT RAIN — dev product, **99 R$**

- **Gets:** for 20 seconds banknotes fall from the ceiling over every desk on
  the floor. Every note carries the buyer's face. PA banner: *"THE CEILING IS
  PAYING OUT. COURTESY OF {name}."* The notes are props. The Bank does not
  move.
- **Why it sells:** it is the Round for the Floor made louder, it is paying to
  be seen by everybody present (PLS DONATE, Steal a Brainrot's server luck at
  249). The face on the notes makes it personal.
- **Tone:** the firm is broke and the ceiling is raining money anyway.
  Straight-faced, no exclamation marks.
- **Reuses:** the money gun's note particles, Gold Flex's headshot-on-the-note
  (`Passes.luau`, `FACE_PX`), the PA banner from PROD_ROUND, Stunts teardown.
- **Effort:** S–M. **Policy:** clean (cosmetic, deterministic).

### 2. THE SIGNING BONUS, repositioned as the starter pack — pass, **99 R$** (from 149) [HER CALL on price]

- **Gets:** unchanged — Navy Pinstripe, Gold Aviators, The Fern.
- **Why:** the first purchase is the biggest lever on paying players, and
  Audience Expansion pays an extra 35% on new players' purchases. 149 is
  priced like a mid-tier pass. 99 (or 79) is a first-purchase price.
- **Changes:** first card in GAMEPASSES for anyone who owns nothing; offered
  **once**, after the first survived day (the SHOP phase or the CASHOUT card),
  never inside the tutorial film, no countdown. Fix the note: *"Cheaper than
  buying the three"* compares Robux to Cash; say *"About six days of Cash,
  on day one."* (8k + 6k + 1k = 15,000 = six days at 2,500.)
- **Note:** this bundle already breaks the proposal's §2.1 rule "Robux must
  not buy anything Cash can buy". That is fine for a starter pack (it is a
  time-saver, and common), but it should be a known exception, not a
  precedent.
- **Effort:** S. **Reuses:** everything already built.

### 3. THE BAND — dev product, **149 R$**

- **Gets:** a marching band comes out of the lift, does one lap of the floor
  playing, and leaves (about 25 s). *"HIRED BY {name}. NOBODY KNOWS WHY."*
  Trading carries on.
- **Why:** the most expensive server-wide moment gives big spenders somewhere
  to go above the Round; it is the visual joke the NOISE_COPS event already
  sets up (*"Someone hired a marching band for a Tuesday"*), and now the
  someone has a name.
- **Reuses:** the chimp band's marching-band props (minus chimps), NpcFactory,
  the lift arrival used by stunts, SoundBank.
- **Effort:** M. **Policy:** clean. Must **not** reuse NOISE_COPS's 10-second
  floor freeze — that would be a paid griefing tool.

### 4. A ROUND FOR THE FLOOR, sold where people are — existing, **75 R$**

- **Change, not a new product:** today it is only sold at the vending
  machine with F. Add it to the **DeskShop during the 75-second SHOP phase**
  (everyone is together and idle) and to the **leaving do** (the CASHOUT
  scene, the one moment people are celebrating). Same receipt handler.
- **Optional second tier** [HER CALL]: *THE GOOD STUFF*, 149 R$ — bottle and
  a cigar for everyone, plus the band's horn sting.
- **Effort:** S. **Reuses:** `Interactables:giveRound`, DeskShop, the leaving do.

### 5. RING THE BELL — dev product, **49 R$**

- **Gets:** a brass bell on a stand by the lift. The buyer rings it; the
  whole floor hears it; the PA says *"Somebody has rung the bell. Nothing has
  happened."* with their name.
- **Why:** the cheapest server-wide moment is the trial purchase (30–80 R$
  is the first-purchase band). It teaches that the floor-wide products exist.
- **Reuses:** the chant pass's BELL sound slot (`BELL_ID`), the PA banner.
- **Effort:** S (the bell stand is Studio geometry — **not while she is
  playtesting**). **Policy:** clean.

### 6. ROBLOX PLUS — the sign-up prompt and a member's perk — **0 R$ to the player, 250 R$/month to us** [HER CALL]

- **Gets:** a Plus member wears *THE LANYARD* (gold, "VISITOR — PLUS"). A
  non-member sees one quiet card in the menu shop footer that calls
  `PromptRobloxSubscriptionPurchase` (after checking `HasRobloxSubscription`).
- **Why:** one sign-up through our prompt pays up to **750 R$**, more than
  every pass except a bundle. Roblox pays the subscriber's discount, so
  nothing else we sell earns less.
- **Tone:** the lanyard is a visitor's pass. That is the joke.
- **Effort:** S. **Policy:** documented and allowed; never mid-run, never
  repeated after a decline in the same session.

### 7. THE EXECUTIVE PACKAGE — pass, **699 R$**

- **Gets:** all five passes (Floor Boss, Wardrobe, Gold Flex, Chant,
  Loadout). They total 895 R$, so it is a genuine 22% saving, permanently.
- **Why:** RSE2 sells an All Gamepasses Bundle at 999 R$. Whales buy the
  top line.
- **Catch:** a pass price cannot vary per player, so someone who owns two
  passes would overpay. Show the card **only** to players who own at most
  one pass, and say in the description what it contains.
- **Effort:** S (Purchases treats it as owning each of the five).

### 8. PUT IT ON THE FIRM'S CARD — gifting — dev products at the pass price [HER CALL]

- **Gets:** buy any pass **for a colleague on your floor**. *"Accounts has
  approved a Wardrobe for {name}. Accounts was not consulted."* Banner for
  the floor.
- **Why:** gifting is a social purchase that happens in co-op groups; it
  also turns one payer into two owners who might buy more.
- **Needs:** a dev product per giftable pass; the gift saved in the
  recipient's profile; ownership = pass **or** gift; refuse if they already
  own it. **Breaks the boot assert** "a dev product may not carry permanent
  contents", so it needs a deliberate `kind = "gift"` exception. If regional
  pricing is on, the User Price Level API check is required.
- **Effort:** M.

### 9. THE COSTUME PARTY — seasonal pass, **149 R$**, real window [HER CALL]

- **Gets:** four Halloween suits for the office, worn like the Wardrobe
  suits. The description names the window: *"On sale until 2 November. It
  will come back next October."* (Or: *"It will not come back."* Pick one
  and keep to it.)
- **Why:** Baddies' Halloween Pass is 799 R$; seasonal content brings lapsed
  players back, which Audience Expansion pays extra for. The SPOOKY set piece
  already exists.
- **Catch:** the **publish hold**. If the game is not live by mid-October,
  hold this for Christmas (*THE OFFICE PARTY*).
- **Effort:** M (Wardrobe suits are colours + lapel until A11's real
  clothing exists). **Reuses:** `PASS_COSMETICS`, Wardrobe.

### 10. THE DESK MOVES — emote pack, pass, **99 R$**

- **Gets:** four more emotes: the slow clap, counting a stack with a licked
  thumb, the lean-back with feet on the desk, shouting into two phones at once.
- **Why:** emotes are expression, they are seen, and The Chant shows the
  slot works. Cheaper than The Chant so it is an easy second purchase.
- **Reuses:** MechanicsEmotes, ChantPad, `EMOTE_SECONDS`.
- **Effort:** M (animations).

### Considered and not in the ten

| idea | verdict |
|---|---|
| **Paid private servers** | [HER CALL] Turn on at **100 R$/month** — that is the most a Plus member's free use can pay us. **But** our runs teleport into *reserved* servers in the Floor place, and the Plus payout counts time in the *paid private server* itself (the menu), so it would pay almost nothing unless a private server runs the day in place. M effort. Revisit after publish |
| **A separate VIP pass** | No. The Floor Boss *is* the VIP pass (corner desk, gold, typed nameplate). A second status pass splits the same buyer. RSE2's VIP is 2x rewards, which §3 rules out |
| **Experience subscription** ("THE EXPENSE ACCOUNT", 149 R$/month: a free Round each run plus a monthly suit) | Later. It promises monthly content, and can only be priced in Robux unless she verifies her ID |
| **Cross-server billboard** — buyers' names on the Floor Desk LIVE segment in every server | [HER CALL] Good add-on for #1, #3, #5 once live. Use MessagingService; the DisplayName travels in the record (names convention). No typed text |
| **Top spenders board** | No. A spending leaderboard aimed at a young audience is the kind of pressure the USyd study criticises. A plaque showing who bought the **last** round is fine |
| **Rewarded ads** | Not eligible until 100K DAU |
| **UGC tie-in** (a Floor Boss lanyard sold as a real avatar item, 70% to us when sold in-game) | Later. L effort, needs age verification + Plus |
| **Selling Cash stunts for Robux, or renting them** | No. It blurs the two tiers, and the Cash stunts are what Cash is for |

---

## 5. QUICK WINS on the current store

| # | change | why | effort |
|---|---|---|---|
| Q1 | **Read live prices** from `MarketplaceService:GetProductInfo(id, InfoType.GamePass / Product).PriceInRobux` (cached) instead of `Config.ROBUX[].price`; then **turn on regional pricing** for every pass and product (not the gift products until the User Price Level check exists) | Regional pricing averages +26% paying users, and a hard-coded price would show the wrong number in Brazil/Philippines/Mexico. Roblox's Dynamic Price Check tool flags hard-coded prices | S |
| Q2 | **Reorder GAMEPASSES.** Today the order is the `Config.ROBUX` order: Floor Boss, Wardrobe, Gold Flex, Chant, Loadout, *then* the bundle, then the products. Show the Signing Bonus first to players with no purchases; Floor Boss first for everyone else (it anchors the price of the rest) | The cheapest door should be the first one a new player sees | S |
| Q3 | **Fix Gold Flex for buyers without the Cash gun.** `Passes:_finishGun` only gilds a money gun you already hold. Once ownership is enforced (it turns on by itself when all six pass ids are pasted), a buyer without 25,000 Cash's gun gets **nothing**. Either the pass grants the gun while owned, or the description says "needs the Money Gun (25,000 Cash)" and the card says so before the prompt | "A purchase must deliver what it says" — the one live compliance risk in the store | S |
| Q4 | Signing Bonus note: replace "Cheaper than buying the three" with "About six days of Cash, on day one." | Comparing Robux to Cash as "cheaper" is a reference price in a different currency | S |
| Q5 | Sell the Round (and later #1, #3, #5) in the **SHOP phase** and at the **leaving do**, not only at the vending machine | Those are the two moments everyone is together and not trading | S |
| Q6 | One **first-purchase card**, after the first survived day, dismissible, no timer, never again that session | Post-tutorial is where a starter offer converts; urgency timers are the practice players resent | S |
| Q7 | After any purchase, the **buyer** hears a cash-register sting and the floor sees the banner | Social proof is what sells the next one. The register sound is already in the bank | S |
| Q8 | Decide the **cigar** and the **Cash prices** before pasting the last pass id (OPEN_ITEMS A3) | The ownership switch is automatic; the money gun and champagne leave everyone's backpack that day | her call |
| Q9 | Keep Snack at 25 and Round at 75. Leave the five passes at their prices until there is real sales data (Price Optimization needs 60,000 transactions/month) | The ladder is already sensible | — |

---

## 6. What needs Andrew

1. Prices: Signing Bonus 149 → 99 (or 79)? (#2)
2. Roblox Plus prompt + the lanyard perk (#6)
3. Gifting, and the boot-assert exception it needs (#8)
4. Halloween window vs the publish hold (#9)
5. Paid private servers on or off (§4 table)
6. Cross-server name billboard (§4 table)
7. Gold Flex fix: grant the gun, or gate the purchase (Q3)
8. The Cash multiplier stays out (§3) — confirm; if ever in, only the flat
   per-day stipend and a leaderboard it does not touch

Suggested build order once she has answered: Q1–Q7 (one small lane) → #1
MAKE IT RAIN → #5 RING THE BELL → #3 THE BAND → #7 bundle → #6 Plus →
#8 gifting → #10 emotes → #9 when the calendar fits.

---

## Sources

- RSE2 game page and passes (Rolimons): https://www.rolimons.com/game/110527353762049 · VIP https://www.rolimons.com/gamepass/1906688160 · Max Leverage https://www.rolimons.com/gamepass/1907612139 · Insider https://www.rolimons.com/gamepass/1907396178 · Overnight Desk https://www.rolimons.com/gamepass/1918719154
- Dress to Impress / Brookhaven pass prices: https://www.sportskeeda.com/roblox-news/dress-impress-gamepasses-all-passes-price-details · https://bloxboom.com/blog/dti-vip-price-perks-and-is-it-worth-it
- Baddies Halloween Pass (799 R$): https://www.sportskeeda.com/roblox-news/baddies-halloween-pass-all-rewards-premium-price
- Steal a Brainrot server luck: https://buffget.com/news/steal-a-brainrot-roblox-guide-cheapest-robux-and-auras
- PLS DONATE model: https://profitable.app/roblox/games/pls-donate · donation boards: https://devforum.roblox.com/t/donation-board-in-game/2170590
- Global purchasable events (DevForum): https://devforum.roblox.com/t/how-can-i-make-a-global-event/2529695
- Roblox Community Standards (gambling, misleading monetization): https://about.roblox.com/community-standards
- Paid random items policy: https://create.roblox.com/docs/production/monetization/paid-random-items
- Content maturity (gambling, social hangouts): https://create.roblox.com/docs/production/promotion/content-maturity
- Developer products (price limits, cross-game end 30 May 2026): https://create.roblox.com/docs/production/monetization/developer-products
- Subscriptions: https://create.roblox.com/docs/production/monetization/subscriptions
- Regional pricing: https://about.roblox.com/newsroom/2025/04/roblox-launches-regional-pricing-for-in-experience-items · dev products: https://devforum.roblox.com/t/introducing-regional-pricing-for-developer-products/3971235
- Creator Rewards (replaced Premium Payouts): https://devforum.roblox.com/t/introducing-creator-rewards-earn-more-by-growing-the-community/3777628 · https://roblox.fandom.com/wiki/Creator_Rewards
- Roblox Plus: https://about.roblox.com/en-au/newsroom/2026/04/introducing-roblox-plus-subscription · https://create.roblox.com/docs/production/monetization/roblox-plus · https://tubefilter.com/2026/04/13/roblox-plus-creator-payouts
- Rewarded video ads eligibility: https://devforum.roblox.com/t/more-creators-can-now-use-rewarded-video-ads/3838678
- Avatar items sold in-experience (40/30 split): https://create.roblox.com/docs/en-us/monetize-avatar
- Stock-market sims vs gambling (DevForum): https://devforum.roblox.com/t/is-this-game-regarding-the-stock-market-allowed/1041623
- Pay-to-win vs TOS (DevForum): https://devforum.roblox.com/t/question-about-tos/3312861
- Misleading monetization study (USyd, 2026): https://ses.library.usyd.edu.au/handle/2123/35033 · https://projectgit.com.au/reports/roblox-monetisation.pdf
- Conversion benchmarks / starter pack (third-party guide): https://generalistprogrammer.com/tutorials/roblox-game-monetization-complete-revenue-strategy-guide
- Monetization foundations (Roblox): https://create.roblox.com/docs/production/game-design/monetization-foundations
