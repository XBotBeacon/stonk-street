# BrokeStreet — Overnight Build Brief

**Written 2026-09-27 ~05:15. Goal: wake up to a complete, playable first run.**

This is the refined version of the request. It is the spec of record for tonight's
work. Where it conflicts with DESIGN.md, DESIGN.md wins on *game design* and this
brief wins on *scope and sequencing*.

---

## The one sentence

> Take BrokeStreet from "a market simulation with no way to start it" to
> "a complete first run: you launch the game, see a real loading screen, land in a
> menu, matchmake or go solo, walk into the office, play a full day loop with news,
> events and heat, and mess around with props that are funny."

---

## Definition of done

A player can, without touching Studio's explorer:

1. Join → see a **branded loading screen** that actually waits on real preloading.
2. Land in the **menu place**: camera locked on the office, character frozen, a
   full-screen GUI over the top.
3. Choose one of: **Quick Match** · **Create Private Lobby** (6-char code) ·
   **Join by Code** · **Browse Public Lobbies** · **Solo**.
4. Party up to 4, pick difficulty, ready-up, host presses START.
5. Arrive in the **game place** on a reserved server, character unfrozen, at a desk.
6. Play a full day: PREP → TRADING (news + random events fire) → SETTLEMENT →
   DEBRIEF → SHOP → next day, with rising quota.
7. Do something shady, watch **Heat** climb, get **arrested** and jailed.
8. **Collapse** → run summary → back to menu.
9. Along the way: fire a money gun, count real money in the cash machine, read a
   newspaper on the toilet, shoot hoops, shred paperwork, flip a desk.

---

## Hard constraints (do not violate)

- **C1 — Config is the only source of truth.** Every number goes in
  `src/shared/Config.luau`. No magic numbers in services or UI.
- **C2 — Server authority.** All price, PnL, Bank, Heat and phase maths server-side.
  Clients render and send intent only. Never trust a client number.
- **C3 — Every Bank mutation goes through `Bank.luau`.** One pool, one writer.
- **C4 — `Round.luau` is the only authority on phase.** Nothing else sets phase.
- **C5 — Batched remotes.** One tick packet for the whole market. Never per-asset,
  never per-price-change.
- **C6 — Rojo owns `src/`, Studio owns geometry.** Never hand-edit code in Studio.
- **C7 — Roblox policy.** Bank is never purchasable and never cashable out. Robux
  touches cosmetics only. No randomised paid items. UI copy never says bet, wager,
  gamble, jackpot, spin or casino. (DESIGN.md §10a.)
- **C8 — Tone: PG-13 cartoon greed.** Money, ego, chaos. No drugs, sex, profanity.
- **C9 — Frame 04's event is off-limits.** Only its ticker strip is usable.
- **C10 — It must run.** A beautiful system that errors on join is worth less than
  a plain one that works. Every lane ends with the game actually launching.

---

## The place architecture — and the one thing Andrew must do

The request: a **menu place** (same map as a backdrop, player locked into a GUI —
matchmaking, private codes, public lobby browser, settings, shop, leaderboards),
and a separate **game place** you teleport into and actually play. Plus solo for
people without friends.

That is two published places. There is currently **one** (`75778569375588`).
Publishing the second requires her Roblox account, so it cannot happen tonight.

**Resolution — one codebase, role-driven, with a working fallback:**

```lua
Config.PLACES = { MENU = 75778569375588, GAME = 0 }   -- 0 = not yet published
```

- `PlaceRole.luau` resolves the server's role from `game.PlaceId`.
- In Studio (where PlaceId is unreliable) it uses `Config.STUDIO_ROLE`, default
  `"GAME"`, so playtesting hits the real game immediately.
- **If `PLACES.GAME == 0`**, party launch does not teleport. It runs the round in
  the *current* server: menu closes, character unfreezes, run starts. The whole
  loop is playable as a single place.
- **When the real game placeId is filled in**, the exact same button reserves a
  server and teleports. No rewrite — one number.

This is not a shortcut around the request. It is the only way to deliver a
*testable* first run tonight and the *real* two-place flow the moment the second
place exists. Leave `docs/notes/PUBLISH_SECOND_PLACE.md` with the 2-minute instructions.

**Matchmaking mechanics (menu place):**

- Lobby registry = `MemoryStoreService` SortedMap, entries expire ~120s, heartbeat
  refresh. Works in Studio with API access enabled.
- Record: `{ code, hostUserId, hostName, difficulty, members, max, public, launchCode }`.
- Host START → `TeleportService:ReserveServer(GAME)` → writes `launchCode` into the
  record → members poll their record (~1s), see it, teleport to the same reserved
  server. Polling beats MessagingService here: fewer moving parts, no dropped events.
- Quick Match: pick the fullest public lobby with space, else create one.
- Solo: skip the registry, launch immediately.

---

## Workstreams

Foundations are laid first by one writer because everything imports them.
Then four lanes run in parallel on **disjoint files**. Studio geometry is
serialized — one Studio instance, one driver.

### Phase 0 — Foundations (single writer, blocking)

`src/shared/Config.luau` · `src/shared/Remotes.luau` · `src/shared/PlaceRole.luau`
· `src/shared/Format.luau` · `src/client/UI/Theme.luau`

Everything downstream depends on these existing and being stable. Nothing else
may edit them afterwards.

### Lane A — Run systems (server)

**Owns:** `Services/News.luau` `Services/Events.luau` `Services/Heat.luau`
`Services/Shop.luau`, edits to `Services/Round.luau` and `Main.server.luau`.

- **News** — headline scheduler. `NEWS_SIGNAL_RATIO` 45% actually move price.
  Fires `NEWS_LEAD_TIME` 4s before the price reacts; that gap is the skill window.
  Routes to both phone feed and TV lower-third.
- **Events** — the seven from DESIGN §6 (Flash Crash, Short Squeeze, Fed Rate Shock,
  Whale Buy, Exchange Outage, Rug Pull, Bull Run). Each **telegraphs a beat before
  it lands** — the "oh no" moment is the feature. Party-wide alert banner (Q-A: yes).
  Min 45s apart, chance scaled by difficulty.
- **Heat** — party-wide meter, personal attribution. Clean trading = zero Heat.
  At 100: elevator dings → doors open → cop walks → cuffs the largest contributor
  → jail 45s, 15% of Bank seized. Teammates keep trading. Bail from Bank (Q-C: yes).
- **Shop** — shady + clean items from DESIGN §7, spent from the shared Bank.
  Purchases are announced to the whole party (Q-B: yes).
- **Round** — wire the above in; add run start/stop driven by Party; make
  COLLAPSE produce the run-summary breakdown (Q-F: yes).

### Lane B — Menu, party, matchmaking, persistence

**Owns:** `Services/Party.luau` `Services/Save.luau`, `client/UI/Menu*`.

Menu GUI: PLAY · QUICK MATCH · PRIVATE LOBBY · JOIN BY CODE · BROWSE · SOLO ·
SETTINGS · SHOP · LEADERBOARD. Camera locked to a scripted office view, character
anchored and hidden. Party panel with member list, difficulty picker, ready-up.
`Save.luau`: persistent **Cash**, cosmetics owned, run history, leaderboard stats.

### Lane C — Client UI: loading screen, trading terminal, HUD

**Owns:** `client/UI/Loading*` `client/UI/Terminal*` `client/UI/HUD*`
`client/UI/Alerts*`, edits to `TradingTerminal.client.luau`.

- **Loading screen** — `ReplicatedFirst`, removes the default Roblox splash, shows
  BrokeStreet branding, a real `ContentProvider:PreloadAsync` pass with honest
  progress, and rotating tips. Does not lie about progress.
- **Trading terminal** — replicate `reference/frames/05_TRADING_GUI_MASTER.png`
  exactly: candlestick chart, asset tabs, leverage ladder x1→x100, stake stepper,
  LONG/SHORT, open positions with live PnL, liquidation warnings.
  **Fix the known bug:** clamp the stake stepper to the affordable balance and grey
  out steps that cannot be paid for (docs/notes/ISSUES.md).
- **HUD** — day, quota, phase timer, trading beat, shared Bank, Heat meter.
- **Alerts** — event banner, news toast, liquidation slam, quota warning.

### Lane D — Interactables ("the funny stuff")

**Owns:** `Services/Interactables.luau`, `client/Interact*`, prop scripts.

PG-13 cartoon greed. Each must be *physically* satisfying, not a popup:

- **FLEX money gun** — fires real flying cash parts that flutter and settle.
- **Cash counting machine** — feed it cash, it **actually counts**, digits climb,
  it riffles, it reports a real number. (Called out by name in the request.)
- **Newspaper on the toilet** — sit, raise paper, read *actual live headlines*
  from NewsService. The joke lands because it is a real information channel.
- **Basketball hoop** — physics ball, scoring, streak counter on the board.
- **Paper shredder** — feed it documents, shredding animation. Heat-flavoured.
- **Desk flip** — rage emote when you get liquidated.
- **Vending machine** — cosmetic snacks, no market effect (C7).
- **Cigar, champagne spray, chair races** — pure flex.

### Phase 3 — Studio geometry (serialized, single driver)

Models and placement for anything Lane D needs that does not exist: toilet fit-out,
cash machine internals, money-gun ejector, shredder, ball, plus jail entry and
animated elevator doors for the arrest sequence.

### Phase 4 — Integration, live test, cleanup

Launch the game in Studio through the MCP. Walk the whole definition-of-done list.
Fix what breaks. Update `DESIGN.md` build order and `docs/notes/ISSUES.md`. Save the place.

---

## Reporting

`docs/notes/NIGHT_LOG.md` — append what landed, what broke, what was left. Written for
someone reading it cold at 8am with no memory of this session. Honest: if a lane
did not finish, it says so and says why.
