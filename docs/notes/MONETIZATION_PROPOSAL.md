# PROPOSAL — MONETIZATION & THE SHOP ECONOMY

**Nothing in here is built.** This is the case for a set of decisions, written
to be argued with. Andrew picks; the next lane implements.

Scope chosen 2026-09-27: **gamepasses + cosmetic dev products**. The
Cash-multiplier pass was flagged as a possible TOS problem — §1.3 says she is
right, and gives the version that is not.

---

## STATUS — what has been built since this was written

Overnight 2026-09-27. Full detail at the top of `docs/notes/ISSUES.md`.

| section | state |
|---|---|
| §1 compliance frame | Enforced in code. A startup `assert` in `Config.ROBUX` requires every row to state what it gives before purchase |
| §1.3 cash-multiplier pass | **Not built, by her decision and this document's.** Not in `Config.ROBUX` |
| §2.2 gamepasses | All five plus the bundle **in `Config.ROBUX`, id = 0**. 2026-10-02: a pass with a real id gets a live BUY chip in the menu shop and turns OWNED when bought — **but only if its content exists** (`Config.PURCHASES.DELIVERS`). Only the bundle delivers today; the other five stay NOT YET even with an id |
| §2.3 dev products | **BUILT 2026-10-02.** Sold at the vending machine on the floor (F, PAY WITH ROBUX), shown in the menu with ON THE FLOOR. The snack is a Tool of the button you pressed; the round hands everyone a bottle and puts the buyer on the PA banner |
| §2.4 `Purchases.luau` | **BUILT 2026-10-02.** One idempotent `ProcessReceipt` (PurchaseId saved in the profile before PurchaseGranted), cached + retried `UserOwnsGamePassAsync`, both prompt-finished signals. Suite `Dev/Tests/Purchases` |
| §2.5 create the products | **Hers.** Exact list, prices, copy and where each id goes: `docs/notes/MONETIZATION_SETUP.md`. Create three now (bundle, snack, round) |
| §3.1 the six clean items | Verified dead, now **locked client and server** (`Config.SHOP_ITEM_LIVE`). The keep/cut recommendations below are NOT acted on — her call |
| §3.2 cosmetics worn | **BUILT** 2026-09-28 — `Services/Wardrobe.luau`. 21 of the 30 items are visible: 8 worn on the character, 13 placed at the desk you sit at. `Save:ownsCosmetic` exists at last. Not covered: the 4 stunts (events lane) and 2 tool items with no tool template |
| §3.3 bail button | **Not built** |
| §4 ownership | Still **OFF** (`ENFORCE_COSMETIC_OWNERSHIP = false`). 2026-10-02: the check is now the §4 shape, Cash tier OR Robux tier, and it **turns on by itself** when every pass has a real id (`Config.cosmeticOwnershipEnforced`). Forcing it earlier is still one line |

Two things happened that this document did not anticipate:

- **A second shop was found to be missing entirely.** The 75-second between-days
  SHOP phase had no client at all. Built: `src/client/UI/DeskShop.luau`.
- **A codes feature was added** (`Config.CODES`, `Save:redeemCode`), taken from
  the shop-format reference. Cash only, never random, one per account.

Her recorded decisions from the questions in this document: gamepasses **plus**
cosmetic dev products · everything stays **free for now** · **no** cash boost
· **no** admin abuse ("corny") · the clean items were **not** to be wired yet.

---

## 0. What exists today, measured

Not what the docs claim — what a grep of `src/` actually finds.

| | state |
|---|---|
| Robux | **`MarketplaceService` appears nowhere in `src/`.** No passes, no products, no receipt handler. Zero. |
| Persistent Cash | Fully working. `Save:addCash`, `CASH_PER_DAY = 2_500`, `CASH_OVERFLOW_RATE = 0.04`, scaled by `difficulty.payoutMult` (1.0 → 2.5) |
| Cosmetics — buying | Working. `Save:buyCosmetic`, `Save:equip`, `profile.equipped` persists **by kind** and survives a rejoin |
| Cosmetics — wearing | **Nothing reads `equipped`.** Nothing is ever put on a character |
| Cosmetic ownership | **`Save:ownsCosmetic` does not exist.** `Interactables.luau:82` has the hook commented out, calling a method nobody wrote |
| Shady shop items (6) | Live. `Shop:use` dispatches `INSIDER_TIP` and the five manipulations, Heat is charged |
| Clean shop items (6) | Bought, owned, broadcast, **consumed by nothing** |
| Bail | `Heat:bail()` works and is priced. **No UI calls it** |

So the shop's plumbing is finished and roughly half the taps are not connected
to anything.

---

## 1. The compliance frame

This goes first because it removes options rather than adding them, and
because a trading game asking for Robux is the exact shape a moderator looks
at twice.

### 1.1 The three invariants (DESIGN.md §10a, restated)

1. **Robux buys Cash-side things only.** Never Bank, never Heat relief, never
   leverage, never tips, never quota. The two-currency split is the structural
   guarantee and it already holds: nothing in `src/` can move Robux into Bank
   because nothing in `src/` knows what Robux is.
2. **Cash is never purchasable.** It is earned by surviving days. This is the
   load-bearing one — the moment Cash has a Robux price, every Cash purchase
   becomes a Robux purchase and invariant 1 is decorative.
3. **Nothing bought with Robux has a randomised outcome.** See §1.2.

### 1.2 The rule that kills the obvious vending machine

A "mystery snack" button is a **paid random item**, and that is the
highest-risk category there is. Every Robux purchase in this game must state
exactly what it gives **before** the button is pressed.

This is not a large sacrifice. A vending machine with six labelled buttons is
funnier than one with a question mark on it, because the joke is that you paid
real money for a labelled bag of crisps that does nothing.

### 1.3 Why the Cash-multiplier pass is the risky one, and the safe version

Andrew's instinct is right, and the reason is more specific than "boosts are
bad". Coin doublers are everywhere on Roblox and are fine. The problem is
**what this particular one would multiply**.

The Cash payout has two halves:

```lua
Config.CASH_PER_DAY       = 2_500  -- flat, per day survived
Config.CASH_OVERFLOW_RATE = 0.04   -- 4% of quota OVERFLOW
```

The second half is a **variable return determined by a chance-driven market**.
A pass that multiplies it means Robux buys a larger stake in an uncertain,
chance-determined payout. Whether or not that is technically prohibited, it is
the single hardest thing to defend in a game that already looks like a trading
floor, and the cost of being wrong is the experience, not a warning.

**The safe version, if it is ever wanted:** multiply `CASH_PER_DAY` only — the
flat stipend for surviving a day — and never touch `CASH_OVERFLOW_RATE`. The
payout is then fixed and knowable before purchase: *"+2,500 Cash for every day
you survive."* Same progression feel, no variable return.

**Recommendation: do not ship it in v1 either way.** It is the one product that
needs an economy pass, and there are seven better ones that do not.

---

## 2. THE PROPOSAL — what to sell

### 2.1 The structural decision that comes first

**Robux must not buy anything Cash can buy.** Two separate tiers:

- **Cash tier** — the eight cosmetics in `Config.COSMETICS` today. Earned,
  never behind Robux, ever.
- **Robux tier** — items Cash cannot reach. Louder, and mostly *social*.

If the money gun is both 25,000 Cash and 149 R$, the pass is worthless to
anyone patient and the Cash economy is an insult to anyone who paid. Keeping
them disjoint makes the free game whole and gives Robux something real.

### 2.2 Gamepasses — one-time, permanent

Prices are starting points, not conclusions.

| pass | R$ | what it is | why it sells |
|---|---|---|---|
| **THE FLOOR BOSS** | 299 | The corner desk, gold everything, and a nameplate you type yourself (filtered) | The flagship. Everything in it is visible to the other three players from across the floor. Status you cannot grind |
| **THE WARDROBE** | 199 | The Robux-only outfit set — not the navy pinstripe, something that should not be worn to work | Expression, and it stacks with the Cash suits rather than replacing them |
| **GOLD FLEX KIT** | 149 | A gold money gun **skin**, and the bills it fires carry your face | The gun itself stays Cash-buyable. This is the skin. Reuses the currency art pipeline built this week |
| **THE CHANT** (emotes) | 149 | The chest-thump and the hum, plus two more | DESIGN.md §10 names emotes (frame 11). Ties straight into the `THE CHANT` event in the events lane |
| **EXTRA LOADOUT SLOTS** | 99 | More saved cosmetic loadouts | Named in §10. Pure convenience, zero design risk, the cheapest thing here to build |

**Explicitly NOT sold, and written down so nobody adds them later:** insider
tips · Heat reduction · arrest immunity · bail · leverage · Bank top-ups ·
quota reductions · extra position slots · a second chance after collapse.

### 2.3 Dev products — repeatable

Two, and the second one is the good one.

| product | R$ | what it is |
|---|---|---|
| **A snack from the machine** | 25 | Six labelled buttons. You get the one you pressed. You can hold it and eat it. It does nothing |
| **A ROUND FOR THE FLOOR** | 75 | Every player on the floor gets a champagne bottle, and the banner says who bought it |

**A ROUND FOR THE FLOOR is the best product in this document** and it should be
built first. It is mechanically nothing, it is impossible to read as an
advantage, it is funny, and the thing it actually sells is being the person who
bought everyone a drink in front of three other people. That is a Robux sink
with no design cost at all.

It also fixes the vending machine, which `docs/notes/ISSUES.md` currently lists as
*"🟡 Vending machine does nothing."*

### 2.4 The engineering notes that will bite

- **`ProcessReceipt` can only be set once for the whole game** and must be
  idempotent — Roblox re-delivers a receipt until it is granted. One handler,
  owned by one service; most likely a new `Services/Purchases.luau`.
- Dev products are prompted where the machine is, so the receipt handler lives
  in the **GAME** place. Gamepasses are bought in the **MENU** place.
  `UserOwnsGamePassAsync` reads correctly across both, so ownership is fine —
  receipts are the half that is place-bound.
- Cache `UserOwnsGamePassAsync` per player per session and refresh on
  `PromptGamePassPurchaseFinished`. It is a web call, and the shop UI will ask
  for it on every repaint otherwise.
- **Ids go in a `Config.MONETIZATION` table initialised to `0`**, exactly the
  pattern `Config.PLACES.GAME = 0` already uses: the code is fully built and
  completely inert until Andrew fills in real ids, and nothing else changes
  on the day she does. Nothing gets committed with a guessed id.

### 2.5 What only Andrew can do

Create the products in the Creator Dashboard for place `75778569375588` and
send the ids. Nothing above can be tested — not even in Studio — until they
exist.

---

## 3. THE SHOP ECONOMY — the half that is already paid for

Twelve Bank items exist. Six work. This section is about the other six, and it
is mostly a *cut* list, because two of them sell something the player already
has.

### 3.1 The six clean items — keep four, cut two

| item | Bank | verdict | reasoning |
|---|---|---|---|
| `EXTRA_SLOT` | 22,000 | **KEEP** | Trade already has a position-slot cap. One `Shop:has` read. The cheapest real feature here |
| `INDICATORS` | 16,000 | **KEEP** | Half-built already — the chart has SMA, OHLC and volume. This gates existing UI rather than building any |
| `COFFEE` | 4,000 | **KEEP** | +25% walk speed for a day. One line, and "tastes like the carpet" is worth 4,000 on its own |
| `SECOND_MONITOR` | 28,000 | **KEEP, rescoped** | "Watch two assets at once" inside the terminal is a big rebuild. The desk already has four physical monitors — make it pin your second asset to the screen beside you instead. Same fantasy, a fraction of the work |
| `BIG_STEPS` | 12,000 | **CUT** | Every stake step works today. Selling them means **taking them away first** so they can be bought back. The lane that built the shop refused to guess on exactly this and was right to |
| `FAST_EXEC` | 14,000 | **CUT** | *"Orders fill instantly. No confirm delay."* **There is no confirm delay.** Shipping it means adding friction to every order in the game so that the fix can be sold. That is the worst shape a shop item can have, even in soft currency |

Cutting two of twelve also makes the shop read better: six shady, four clean,
and everything on the board does something.

### 3.2 Cosmetics have to actually go on

The largest visible gap in the game that is not the events lane: you can buy a
cream double-breasted suit, the purchase persists across sessions, and you look
exactly the same.

Needed:

- `Save:ownsCosmetic(plr, id)` — **does not exist.** The commented hook at
  `Interactables.luau:82` calls it. One method.
- Something that reads `profile.equipped` and dresses the character on spawn
  and on equip. `equipped` is keyed **by kind**, so the shape is already right:
  one outfit, one accessory, one flair at a time.
- The Robux tier joins the same map — a gamepass item is just an id whose
  ownership comes from `MarketplaceService` instead of from
  `profile.cosmetics`.

### 3.3 Bail needs a button

`Heat:bail(payerName)` works, is priced from `Config.BAIL_BASE`, and `Main`
already accepts `{ action = "bail" }` on the trade remote. Nothing calls it. A
teammate is in the cell and there is no way to pay. Small, and it belongs in
this lane because it spends Bank.

---

## 4. Ownership — what stays free, and what does not

Andrew's call, 2026-09-27: **keep everything free for now.** Build the
wearing system and the purchase plumbing; leave `setOwnershipCheck` unwired
until real passes exist. Nothing a playtester can reach gets worse, and the
switch is one line.

Here is exactly what changes on the day that line is uncommented, so it is not
a surprise:

| id | kind | today | the day ownership lands |
|---|---|---|---|
| `MONEY_GUN` | tool | in everyone's backpack | 25,000 Cash. **Never Robux-only** — the gold *skin* is the pass |
| `CHAMPAGNE` | tool | in everyone's backpack | 9,000 Cash |
| `CIGAR` | tool | in everyone's backpack | **Recommend it stays free.** It is the celebration beat after a met quota, and gating it makes an early day emptier for the sake of 5,000 Cash |
| `SUIT_NAVY`, `SUIT_CREAM` | outfit | not worn at all | Cash |
| `SHADES`, `WATCH` | accessory | not worn at all | Cash |
| `NAMEPLATE_GOLD` | flair | not worn at all | Cash |
| Robux tier (§2.2) | all | does not exist | gamepass only, never Cash |

Two things this list makes obvious:

- **Three toys get worse and nothing gets better** on switch-on day, unless the
  wearing system (§3.2) lands first. It should land first.
- The real ownership check is not `save:ownsCosmetic(...)` as the comment says.
  It is `save:ownsCosmetic(plr, id) or passOwned(plr, id)` — Cash tier or Robux
  tier. Worth writing it that shape from the start so it is not rewritten
  later.

---

## 5. Recommended order

1. **`Save:ownsCosmetic` + cosmetics actually worn.** Unblocks everything else
   here and is the biggest visible gap. Ownership still not enforced
2. **Clean items:** wire `EXTRA_SLOT`, `INDICATORS`, `COFFEE` and a rescoped
   `SECOND_MONITOR`. Remove `BIG_STEPS` and `FAST_EXEC`
3. **The bail button**
4. **`Services/Purchases.luau`** — one `ProcessReceipt`, cached pass ownership,
   `Config.MONETIZATION` full of zeroes. Fully built, completely inert
5. **A ROUND FOR THE FLOOR**, which also fixes the dead vending machine
6. Andrew creates the products → ids go in → the §4 switch-on

Steps 1–3 need no decision from anyone and can start immediately. Steps 4–6
need the product list in §2 agreed, and then the ids.

---

## 6. The open questions I could not answer for her

1. **Prices in §2.2 are guesses.** They are shaped like a Roblox price ladder
   and nothing more.
2. **Does the Cash tier stay at its current prices** once Cash is the only way
   to get cosmetics? 25,000 Cash at `CASH_PER_DAY = 2_500` is ten surviving
   days for the money gun. That may be right, or it may be why nobody has one.
3. **Is the `THE FLOOR BOSS` typed nameplate worth the moderation surface?**
   Player-authored text on a visible object needs `TextService` filtering and
   is the only thing in this document that can be abused.
