# BrokeStreet — Design Bible v0.2

Roblox. **4-player co-op.** You and your friends are hopeless traders sharing **one
bank account**, racing a rising daily quota before the firm collapses.

Visual/UI reference: `reference/FRAMES.md` + `reference/frames/`
Tuning numbers: `src/shared/Config.luau` (single source of truth — never hardcode elsewhere)
Live sync: `ROJO.md` (port 34890)

> **v0.2 changed the genre.** v0.1 assumed a competitive trading arena. The transcript
> establishes it's a **co-op quota run** — structurally Lethal Company, thematically
> Wolf of Wall Street. Everything below is rewritten around that.

---

## 1. The pitch

You and up to 3 friends play hopeless traders on one floor of a New York office.
**You all share the same bank account.** You get 5 minutes a day to read the news,
watch live charts and make leveraged trades. At the end of the day the bank is
measured against a quota — and the quota rises every day. Miss it and the firm
collapses and the run is over.

Between days you spend the shared bank on **shady items** that let you manipulate
the market and buy insider information — the only realistic way to beat the late-game
quota. But every shady thing you do raises **Heat**, and when Heat maxes out the
elevator opens and the police walk out.

And the market doesn't play fair. Random events hit without warning and flip
everything upside down.

### The one line that defines the game
> *"When your friend thinks he's the Wolf of Wall Street and invests your whole
> budget into one stock, everyone suffers together."*

**The shared bank account is the entire game.** Every system must route through it.
It is the source of the comedy, the tension, the arguments and the stories players
will tell afterwards. When a design decision is unclear, pick whichever option makes
the shared bank more consequential.

---

## 2. Structure

```
LOBBY
  → choose party size (Solo / Duo / Trio / Squad)
  → choose difficulty (Intern / Broker / Shark / Wolf)
  → vote-ready, launch run
       │
       ▼
┌──── RUN ─────────────────────────────────────────────────┐
│                                                          │
│  DAY N                                                   │
│    ├─ TRADING PHASE  (5:00)                              │
│    │    live charts, phone feed, TV news, shared bank    │
│    │    random events can fire at any moment             │
│    │                                                     │
│    ├─ SETTLEMENT     (0:12)                              │
│    │    bank vs quota — pass or collapse                 │
│    │                                                     │
│    └─ SHOP           (1:15)                              │
│         spend the SHARED bank on shady items + consumables│
│         (every purchase eats into tomorrow's quota)      │
│                                                          │
│  quota rises → DAY N+1                                   │
│                                                          │
│  FAIL → COLLAPSE → run over, persistent cash is banked   │
└──────────────────────────────────────────────────────────┘
```

**Phase durations** live in `Config.PHASE_DURATION`. Trading is **300s**, per the
transcript. (v0.1 misread the chart's `00:15–01:00` axis as the round length — that
axis is just the chart's *visible window*, now `Config.CHART_VISIBLE_CANDLES`.)

---

## 3. Two currencies — keep these strictly separate

This split is load-bearing. It makes the run tense, and it makes monetization safe.

| | **BANK** | **CASH** |
|---|---|---|
| Owned by | the **party**, shared | the **player**, personal |
| Scope | one run, resets | **persists forever** |
| Earned from | trading | surviving days, quota overflow |
| Spent on | shady items, consumables, upgrades | cosmetics, permanent unlocks |
| Measured by quota | **yes** | no |
| Can Robux touch it | **never** | cosmetics only |

**Why it works:** spending Bank in the shop is a genuine gamble, because the shop and
the quota draw from the same pool. Buying an Insider Tip on day 6 might be the only
way to hit quota — or the thing that makes you miss it by exactly that amount.
Meanwhile Cash keeps a losing run meaningful, since you still walk away with
something, and it gives cosmetics a home that never touches the market.

---

## 4. The market

Five assets — see `Config.ASSETS` for live numbers.

| Ticker | Name | Vol | News sens. | Role |
|---|---|---|---|---|
| `BTC` | Bitcoin | highest | 1.35 | The degenerate's pick |
| `GOLD` | Gold | lowest | 0.70 | Safe; spikes when the world burns |
| `OIL` | Crude Oil | medium | **1.60** | Lives and dies by headlines |
| `BNN` | Bananacorp | very high | **1.90** | Meme stock, pumps and dumps |
| `STONK` | Stonk Ind. | medium | 1.15 | "A perfectly normal company" |

**Core tuning insight:** per-tick moves are deliberately *small* (`+1.94%`, `-0.11%`
in frame 05). The drama comes from **leverage**, not volatility. `+1.94%` at `x100`
is `+194%`. Keep base volatility modest and let the multiplier do the shouting.

- Server-authoritative geometric random walk: drift + volatility + event shocks.
- `Config.MARKET_TICK_RATE` = 6 Hz simulation, broadcast at 6 Hz, client interpolates.
- **Never** send a remote per price change per asset. One batched tick packet.
- Leverage ladder `x1 → x100`. Liquidation wipes **only the position's margin**
  (`Config.LIQUIDATION_THRESHOLD`), never the whole bank. Loud and frequent, survivable.

### Why the chart moves — forces, not shapes

**The first version of this was wrong and is worth recording so nobody rebuilds
it.** It kept a library of fourteen chart FORMATIONS — Bart, bull flag, double
top, head and shoulders — rolled one per asset per day, and sprang price along
that path. Playtesting killed it in one sentence:

> *"You only have 14 patterns and two of them are just straight lines and those
> are the only two I see... you're just predicting when things turn concave up
> and when things turn concave down."*

Three things were wrong with it:

1. **Shapes in a real market are residue, not input.** They are what is left
   behind when people trade against each other. Drawing the shape and adding
   noise models the effect instead of the cause.
2. **A library is memorisable.** Fourteen curves, learn them, game solved.
3. `GRIND_UP` and `GRIND_DOWN` were literally `y = x` and `y = −x`. With the two
   staircases, ~40% of Intern days were a straight line.

**Nothing in the model describes a shape any more.** It models forces, and the
shapes fall out. Four sources of movement, deliberately distinct — all tuned in
`Config.MARKET`:

| | What it does | Why it is there |
|---|---|---|
| **Bands** | Three mean-reverting components summed, half-lives 300s / 34s / 7s, plus a slow random walk on fair value itself | Real charts are roughly self-similar — a 1-minute chart resembles an hour chart. Summing across timescales is what produces that. One band gives a wandering line; three give structure inside structure. |
| **Participants** | Momentum traders chase strength; value traders fade extension | Their fight makes a trend persist and then snap. **The turn is emergent** — it happens when the value side finally outweighs the momentum side, which depends on how far and how fast price ran. Never a keyframe. |
| **Liquidity** | The book thins as volatility rises, so impact per order grows | Where acceleration, gaps and stop-cascades come from without any of them being scripted. |
| **Bursts** | Unexplained jumps, rate and size set by difficulty | Sometimes things just happen. |

Plus **level memory**: price remembers the last few swing highs and lows.
Approaching one adds resistance; breaking it releases flow the other side. That
is the structure that makes the chart worth reading for **timing** — which is
deliberately the half of the skill the news feed cannot give you.

News is a fifth input and stays separate: it moves an asset's **fair value**,
and the value traders drag price toward it. A headline is therefore
*intermediated by the market* rather than injected into the price, which is both
more realistic and the reason it leaves a permanent mark.

### Where the skill lives

Decided with Andrew, 2026-09-27: **news gives you DIRECTION, the chart gives
you TIMING.** The feed tells you oil is about to move; the chart tells you to
wait for the pullback. Two skills that stack — a new player can win on news
alone, a good player reads both. That split is why level memory and the
participant model matter: without them the chart carries no timing information
and the feed becomes the whole game.

### Difficulty changes the market's character, not its size

| | Intern | Broker | Shark | Wolf |
|---|---|---|---|---|
| `volatilityMult` | 0.85 | 1.00 | 1.30 | 1.60 |
| `trendPersistence` | 1.30 | 1.00 | 0.76 | 0.52 |
| `burstsPerMin` | 0.5 | 1.2 | 2.4 | 4.0 |
| `burstSize` | 1.0% | 1.6% | 2.4% | 3.4% |
| `correlation` | 0.45 | 0.60 | 0.78 | 0.92 |

- **`trendPersistence`** scales momentum against value. High and a move that
  starts keeps going, so the chart is readable. Low and every push gets faded —
  which is what a whipsaw actually *is*.
- **Bursts scale with difficulty** by explicit request: *"make the random bursts
  of, well, randomness, increase throughout difficulties."* On Wolf things
  genuinely happen for no reason, several times a round.
- **`correlation`** at 0.92 means the whole board moves as one, so spreading
  risk across ten assets stops saving you.

**Measure any of this in a Play session, never the Studio command bar.**
`require()` caches by ModuleScript identity, so an Edit session that loaded
`Config` before these fields existed will silently hand the model an old one. An
earlier round of measurements was invalid for exactly that reason.
### How a news or event move actually behaves

Worth knowing before retuning anything, because it is not obvious from the numbers.

A shock is applied to a decaying channel (`Config.MARKET_SHOCK_DECAY`) that is added
to the asset's drift each step. On its own that produces a *spike that completely
disappears*: the shock decays, the mean-reversion spring wins, and the price returns
to exactly where it started. Measured, before this was addressed, a requested +3.00%
peaked at +1.69% and was back to **+0.00% within 60 seconds** — the pipeline blew up
and by the end of the day oil closed unchanged.

So a shock now also moves the asset's **anchor** — the level the spring pulls toward —
by `Config.SHOCK_PERMANENCE` (0.60) of the move. The resulting shape, averaged over
ten seeds:

| after | 4s | 8s | 12s | 20s | 30s | 60s | 120s |
|---|---|---|---|---|---|---|---|
| +3.0% requested | +1.75 | +2.46 | **+2.70** | +2.62 | +2.33 | +1.91 | +1.81 |

It rises to about 90% of the requested move, then settles on about 60% of it
permanently. That is the intended shape: a sharp reaction, a partial retrace, and a
lasting repricing. Set `SHOCK_PERMANENCE` to 0 to get the old pure-spike behaviour.

**One thing left deliberately unresolved:** `Market:shock()` *also* multiplies by the
asset's `newsSensitivity`, so `Config.EVENTS` magnitudes are requests, not delivered
sizes — BNN's `+15.5%` squeeze lands nearer `+27%` peak because its sensitivity is
1.90. For a market-wide event this variation is character (BNN should lurch harder
than GOLD). For an event already scoped to one asset it arguably double-counts. It is
left as-is because at `x100` anything past ~1% is already a liquidation, so the
difference is academic in play. To back it out, have `Events` bypass the
sensitivity multiplier — one closure in `Main.server.luau`.

---

## 5. Information layer — signal vs noise

Two channels, both replicated from the reference frames:

- **Phone feed** (`07_PHONE_FEED_GUI.png`) — `Donny J. Tramp`, `Trading Memes`, `LCT`
- **Wall TV** (`08_TV_NEWS_BROADCAST.png`) — LIVE badge + headline crawl

News fires **`Config.NEWS_LEAD_TIME` (4s) before the price reacts.** That gap is the
entire skill window.

> **Design rule: only `Config.NEWS_SIGNAL_RATIO` (45%) of posts actually move the
> market.** If every post is a signal, the feed is just a button that prints money and
> reading it stops being a skill. The noise is what makes the signal worth anything.

Examples: `WE ARE IN WAR!` → OIL/GOLD spike, equities dump. `I'm feeling bearish
today` → soft BTC pressure. `Trading Memes` posts → pure noise, always.

---

## 6. Random events — "the market doesn't always play fair"

`Config.EVENT_CHANCE_PER_DAY` = 65%, min 45s apart, scaled by difficulty.

Events are **sharp, legible, and announced a beat before they land** so players get
the "oh no" moment. Proposed set:

| Event | Effect |
|---|---|
| **Flash Crash** | Everything dumps hard for ~20s, then partially recovers |
| **Short Squeeze** | `BNN` rockets; anyone short gets liquidated |
| **Fed Rate Shock** | Global drift flips sign for the rest of the day |
| **Whale Buy** | One random asset spikes ~8% instantly |
| **Exchange Outage** | Trading locked ~15s — you can't close. Pure panic. |
| **Rug Pull** | A held asset craters. Punishes concentration — i.e. punishes exactly the "all-in on one stock" behaviour the pitch describes. |
| **Bull Run** | Everything pumps. The rare gift. |

`❓Q-A — Should events be party-visible with a shared alert banner? Recommend yes: everyone panicking at the same moment is the co-op payoff.`

---

## 7. The shop — shady items

Between days, spent from the **shared Bank**. This is where the Wolf of Wall Street
tone lives. Item design is modelled on **what actually sank Jordan Belfort**:
pump-and-dump manipulation, insider information, bribery, and laundering.

### Shady (generate Heat — see `Config.HEAT_SOURCES`)
| Item | Effect | Heat |
|---|---|---|
| **Insider Tip** | Reveals the next headline before it fires | +14 |
| **Pump & Dump Kit** | Artificially spike an asset you hold — then it craters | +22 |
| **Spoofing Bot** | Fake order-book pressure nudges price your way | +10 |
| **Boiler Room Line** | NPC cold-callers pump a stock you pick | +16 |
| **Offshore Account** | Shelters a slice of Bank from seizure on arrest | +12 |
| **Regulator Bribe** | Cuts Heat — but is itself a crime, so it's a net gamble | +18, −35 |

### Clean (no Heat)
Extra position slot · faster execution · advanced chart indicators · a second monitor
(watch two assets) · coffee (move speed) · bigger stake steps

### Cosmetic (bought with persistent **Cash**, never Bank)
Suits · sunglasses · gold watches · cigars · **the FLEX money gun** · emotes · desk decor

`❓Q-B — Should shady items be visible to the whole party when bought? Recommend yes — "who bought the pump kit?!" is free drama, and it makes Heat a group conversation.`

---

## 8. Heat & arrest

**Clean trading generates zero Heat. Heat is always a choice.** That's what makes it
a real decision rather than a tax.

- Heat is a **party-wide meter** (`Config.HEAT_SHARED`) — the *firm* gets investigated.
- But the arrest lands on **whoever generated the most Heat**. Blame is personal.
  Your friend's greed raises the meter; your greed picks the victim.
- `Config.HEAT_DECAY_PER_DAY` = 10 — lie low and it cools.
- At 100: **elevator dings → doors open → cop walks out → walks to the guilty
  player → cuffs them** (frames 03 → 02). Public, unskippable, funny.
- Penalty: `Config.JAIL_DURATION` 45s benched + `Config.JAIL_CASH_PENALTY` 15% of Bank
  seized. **Teammates keep trading while you're in the cell** — so jail is a co-op
  problem, not a solo timeout. You watch them handle it without you. That's the sting.

`❓Q-C — Can teammates bail you out early by paying from Bank? Recommend yes: it's a great group decision (is he worth $20k?) and it keeps the jailed player socially present.`

---

## 9. Lobby

Pre-run room, separate from the office floor.

- **Party size**: Solo / Duo / Trio / Squad (`Config.PARTY_MODES`), max 4
- **Difficulty**: Intern / Broker / Shark / Wolf (`Config.DIFFICULTIES`) — scales
  quota, volatility, Heat gain, event frequency, and persistent-Cash payout
- Ready-up, cosmetics locker, run-history board, persistent net-worth leaderboard

`❓Q-D — Is the lobby a separate place (teleport) or a room in the same place? Recommend same place, separate room — 4 players is small enough that teleport overhead isn't worth it.`

---

## 10. Monetization

**Rule: sell expression and convenience. Never sell market advantage.**

The information game *is* the game. The moment Robux buys early tips, lower Heat or
higher leverage, BrokeStreet is dead. The two-currency split (§3) enforces this
structurally — Robux touches **Cash** only, and Cash cannot buy anything that touches
the market.

**Sell:** the FLEX money gun (frame 10 — pure visible status, zero gameplay effect;
the single best gamepass in the concept) · suit/shades/watch/cigar packs · emotes
(frame 11) · desk and office decor · nameplate flair · extra cosmetic loadout slots ·
a bigger persistent-Cash multiplier on *completed* days.

**Never sell:** insider tips · Heat reduction · arrest immunity · leverage caps ·
Bank top-ups · quota reductions.

`❓Q-E — Gamepasses only, or also dev products? The vending machine (frame 11) is a natural dev-product sink for consumables — but consumables that affect trading violate the rule above, so it would have to be cosmetic-only snacks/emote-fuel.`

---

---

## 10a. Roblox policy compliance — the hard constraint

Roblox prohibits **simulated gambling**. The line that matters for BrokeStreet:

> Robux — or anything bought with Robux — must never be wagered on a
> chance-based outcome with a variable payout.

A trading game sits close to that line, so the structure has to make crossing it
*impossible*, not merely discouraged. The two-currency split in §3 already does
this; it was a game-design decision first, but it is also the compliance boundary.

### The rules, stated as invariants

1. **BANK is never purchasable.** No Robux product, gamepass, bundle or reward
   ever adds to the shared Bank. Bank is only ever created by trading and only
   ever destroyed by trading, shop purchases and penalties.
2. **BANK is never cashable out.** It cannot become Robux, Cash, or anything with
   real-world value. It resets at the end of a run.
3. **CASH buys cosmetics only.** Robux may buy cosmetics directly, and cosmetics
   never touch the market.
4. **No randomised paid items.** No loot boxes, crates, random cosmetic rolls or
   mystery bundles for Robux. Everything purchasable is bought by name.
5. **No purchased market advantage.** Insider tips, Heat reduction, arrest
   immunity and leverage caps are bought with Bank, in-run, never with Robux.

**Why this holds:** the thing that goes up and down on chance (Bank) can never be
bought, and the thing that can be bought (cosmetics) never goes up or down. There
is no path from real money to a variable-value outcome. Break rule 1 or 3 and the
whole thing becomes a violation, so those two are load-bearing.

### Secondary safeguards
- **Outcomes are skill-influenced, not pure chance.** News telegraphs moves
  `NEWS_LEAD_TIME` seconds before price reacts, so reading the feed is a real
  edge. This is a supporting argument, not the defence — the defence is rule 1.
- **Language matters.** UI copy says *trade, position, quota, margin*. It never
  says bet, wager, gamble, jackpot, spin or casino.
- **The currency is visibly fictional.** "Broke Bucks" with a bull skull, marked
  BACKED BY ABSOLUTELY NOTHING — it cannot be mistaken for real money.

`❓Q-G — Do you want an age rating check before launch? Trading themes are fine for
all ages under these rules, but worth confirming once monetization is wired.`

## 11. Technical architecture

```
ReplicatedStorage/Shared/     ← Rojo: src/shared
  Config.luau                 ✅ written
  Remotes.luau, Types.luau, Format.luau
ServerScriptService/Server/   ← Rojo: src/server
  MarketService    price sim, event shocks, batched broadcast
  RoundService     LOBBY→TRADING→SETTLEMENT→SHOP→COLLAPSE state machine
  NewsService      headline scheduling, 45/55 signal:noise, lead time
  TradeService     open/close, leverage, margin, liquidation, PnL
  BankService      the shared pool — every mutation funnels through here
  HeatService      accrual, attribution, arrest
  ShopService      shady + clean items
  SaveService      persistent Cash, cosmetics, run history (DataStore)
StarterPlayerScripts/Client/  ← Rojo: src/client
  UI/  TerminalUI PhoneUI TickerUI TVUI SplashUI ShopUI LobbyUI HeatUI
  Controllers/  Interaction, Camera, Audio
```

**Non-negotiables**
1. All price/PnL/Bank maths server-side. Clients render only.
2. **Every Bank mutation goes through `BankService`.** One shared pool, one writer,
   full audit trail — otherwise 4 concurrent traders will corrupt it.
3. `RoundService` is the only authority on phase.
4. Batched tick packets, never per-asset remotes.

---

## 12. Build order

1. ✅ Rojo live-sync (port 34890)
2. ✅ `Config.luau`
3. ✅ Map shell — floor, banded walls, ceiling panel lights, window wall
4. ✅ Map props (meshes imported, coloured, placed) — ✅ desk pods (4 interactive), elevator + `12` indicator, bank room + cash counter, vending machine, hoop, TV, dressing, bathroom (3 stalls + an open fourth toilet) · ⬜ cubicles, skyline art, custom meshes for the money gun / cigar / champagne
5. ✅ Server core — Market, Bank, Trade, Round, all server-authoritative, wired in `Main.server.luau`
6. ✅ Trading terminal UI — full frame-05 layout (`client/UI/Terminal.luau`), live candlestick chart on all 4 CRT screens, stake stepper clamped to the shared bank
7. ✅ News layer — `NewsService` (45/55 signal:noise, 4s lead time), phone feed, TV lower third, ticker
8. ✅ Shop + shady items — `ShopService`, party-visible purchases, SHOP phase only
9. ✅ Heat + arrest + jail — `HeatService` + `ArrestStaging` (elevator dings → doors slide → officer walks out → cuffs → cell → release). Cop rig and sealed cell built into the place.
10. ✅ Lobby + difficulty — `PartyService` + menu place: quick match, private codes, public browser, solo, ready-up, difficulty picker
11. ✅ Random events — all seven, each telegraphed 3.5s ahead, party-wide banner
12. 🟡 Cosmetics + monetization — ✅ cosmetic catalogue, persistent Cash, `SaveService`, the FLEX money gun as a working item · ⬜ actual gamepass/dev-product IDs, ownership gating (everything is currently granted to everyone)

**Remaining before this is shippable**, in priority order:
- Publish the second place and fill in `Config.PLACES.GAME` — see `docs/notes/PUBLISH_SECOND_PLACE.md`. Until then matchmaking runs single-place.
- Turn on *Enable Studio Access to API Services* so DataStores and MemoryStore work.
- Sound. `docs/DESIGN_SYSTEM.md` §6 specifies it; none of it is built, including the elevator ding, which that document calls the most important sound in the game.
- Custom meshes for the money gun, cigar and champagne (currently Part placeholders).
- Let a jailed player watch the floor they are missing (see `docs/notes/ISSUES.md`).

---

## 13. Out of scope

**The frame-04 event (plane / 9/11 reference) will not be reproduced.** Only the
ticker UI from that frame is used. The "disaster" event slot is filled by invented,
harmless market events instead (§6).

---

## 14. Open questions

All blockers from v0.1 are resolved by the transcript. Remaining are refinements —
none block the current build order:

- **Q-A** Party-wide event alert banner? *(rec: yes)*
- **Q-B** Are shady purchases visible to the party? *(rec: yes)*
- **Q-C** Can teammates bail you out of jail from Bank? *(rec: yes)*
- **Q-D** Lobby as separate place or same-place room? *(rec: same place)*
- **Q-E** Dev products as well as gamepasses? *(rec: gamepasses only at launch)*
- **Q-F** What happens on collapse — straight to lobby, or a run-summary screen with
  a "best day / worst trade / who cost the most" breakdown? *(rec: the breakdown —
  it's where the shared-bank comedy pays off, and it drives "one more run")*
