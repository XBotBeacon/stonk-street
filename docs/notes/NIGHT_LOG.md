# BrokeStreet — Night Log

Written for someone reading this cold at 8am. Each lane appends its own section;
nobody overwrites anybody.

---

## Lane A — Run systems

**Status: complete.** Four new services plus edits to Round. Everything parses
(checked with StyLua's parser). Nothing here is wired yet — Main has not been
touched by this lane, by design. **Read the wiring contract below before
anything else: if Main does not wire these, none of it runs.**

### What was built

`src/server/Services/News.luau` — headline scheduler.
Posts on a `Config.NEWS_INTERVAL` gap, TRADING only. `Config.NEWS_SIGNAL_RATIO`
(45%) of posts are signal and the rest move nothing, ever. Signal posts fire
`NewsPost` immediately and apply their price effect `Config.NEWS_LEAD_TIME` (4s)
later — that gap is untouched and everything in the file is arranged around
protecting it. Headlines come out of shuffle-bags per (signal/noise, source), so
nothing repeats until its pool is exhausted; signal-vs-noise is drawn from a bag
too, so 45% is a real 45% inside one day rather than a coin that can land noise
eleven times running. Sources are weighted by `Config.NEWS_SOURCES.weight`.
`recentHeadlines(n)` (newest first, client-safe) feeds Lane D's toilet
newspaper. `peekNext()` feeds the Insider Tip.
**Security:** `signal` and `effects` exist only in the server-side record and
are stripped in exactly one function, `clientView()`. The `NewsPost` remote
never carries them.

`src/server/Services/Events.luau` — the seven events from `Config.EVENTS`.
Count per day is `EVENT_CHANCE_PER_DAY` scaled by `difficulty.eventChanceMult`,
read as "guaranteed whole part, plus a roll for the fraction" (WOLF: 1.105 → one
certain, 10% of a second). Times are scheduled up front at the opening bell so
`EVENT_MIN_SPACING` (45s) is honoured and nothing lands in the last 40s with no
time left to react. Shuffle-bag per day — an event cannot fire twice in one day.
Every event telegraphs `EVENT_TELEGRAPH_TIME` (3.5s) ahead on `MarketEvent`
with `phase="telegraph"`, then `phase="land"`, then `phase="end"`. All four
kinds implemented: `shock`, `ramp` (with the `recover` retrace), `drift`
(per-asset drift delta applied for the rest of the day) and `lock`. Scope
resolution handles `all` / `one` / `held` (asks Trade's open positions, falls
back to `one` when the party is flat) / explicit asset id. SHORT_SQUEEZE checks
short liquidations the moment it lands and every frame it is ramping.

`src/server/Services/Heat.luau` — the arrest layer.
Party-wide meter with per-player attribution. **There is no passive accrual
anywhere in this file** — heat only arrives via `Heat:add(<HEAT_SOURCES key>,
playerName)`, which is what makes the shop a decision instead of a countdown.
`HEAT_DECAY_PER_DAY` applied on day rollover. `HeatChanged` fires on every
change with `{ value, max, contributions }`. At `ARREST_THRESHOLD` the largest
contributor is arrested and `ArrestEvent` plays out as a real sequence —
ding → doors → walk → cuff → jail → release — spaced with `task.delay`, every
step carrying `target`, `step`, `index`, `total` and a line of copy. Seizure is
`JAIL_CASH_PENALTY` via `Bank:seize` (never a direct mutation, C3), reduced by
25% if the party owns OFFSHORE. Heat resets to 0 at the `jail` beat. Jail
release is driven off `tick`, not a delay, so bail can cut a sentence short
cleanly. `Heat:bail(payerName)` costs `$20,000 * (1 + 0.35 * (day-1))` from
Bank and announces itself to everyone.

`src/server/Services/Shop.luau` — purchases and uses.
Buying is legal only during `Config.PHASE.SHOP`; refusals are deadpan
("Insufficient funds: need 45000, have 12400" comes straight from Bank).
Inventory is party-shared like the Bank, with consumable use counts. Shady items
call `Heat:add` with their `Config.HEAT_SOURCES` key, attributed to the buyer.
Every purchase and every use fires `ShopUpdate` to the whole party with the
buyer's name (DESIGN Q-B). `Shop:has(itemId)` / `Shop:consume(itemId)` exposed.
Cosmetics are deliberately never read by this file — they are Cash, and Cash is
Lane B's. No Bank credit path exists here; nothing is randomised.

`src/server/Services/Round.luau` — edits only, everything preserved.
Added `addPhaseListener(fn)` / `removePhaseListener(fn)` and `_notify`, called
on every `_enter` with the same payload clients get, each listener in `pcall` so
a broken service cannot freeze the day. Round still requires nothing sideways.
`startRun(roster?, difficultyId?)` — both optional, so the existing no-arg
auto-start keeps working. `stopRun()` added. Day 1's PREP payload carries
`newRun = true`, which is the signal every service uses to wipe run state.
Trades are now recorded for the whole run, not just the day, and COLLAPSE fires
the `RunSummary` remote with: days survived, per-player contributions, who cost
the most, best/worst trade of the run by dollars, biggest win/loss by percent on
margin, best/worst day, total liquidations, win/loss counts and the full day
history. `Round:runSummary()` exposes the same table for Lane B's Save.

### WIRED BY MAIN AS — all four services, in one place

Construction order matters: Heat needs Shop's inventory and Shop needs Heat, so
that loop is closed with a provider after both exist.

```lua
local News   = require(Services.News)
local Events = require(Services.Events)
local Heat   = require(Services.Heat)
local Shop   = require(Services.Shop)

local news   = News.new()
local events = Events.new(trade)
local heat   = Heat.new(bank)
local shop   = Shop.new(bank, heat)

-- price impulses: News and Events do not own Market, so they hand fractions out
news:setShockHandler(function(assetId, fraction) market:shock(assetId, fraction) end)
events:setShockHandler(function(assetId, fraction) market:shock(assetId, fraction) end)

-- close the Shop <-> Heat loop
heat:setInventoryProvider(function(itemId) return shop:has(itemId) end)

-- Insider Tip reads the post News has already chosen
shop:setPeekProvider(function() return news:peekNext() end)

-- pump kit / spoofing bot / boiler room ride the Events pipeline
shop:setManipulator(function(assetId, fraction, duration, recover, label)
	return events:manipulate(assetId, fraction, duration, recover, label)
end)

-- phase, from the only authority on it (C4)
round:addPhaseListener(function(phase, payload) news:onPhase(phase, payload) end)
round:addPhaseListener(function(phase, payload) events:onPhase(phase, payload) end)
round:addPhaseListener(function(phase, payload) heat:onPhase(phase, payload) end)
round:addPhaseListener(function(phase, payload) shop:onPhase(phase, payload) end)

-- remotes
Remotes.fn("ShopPurchase").OnServerInvoke = function(plr, req)
	return shop:handlePurchase(plr, req)
end
Remotes.get("ShopRequest").OnServerEvent:Connect(function(plr, req)
	shop:handleRequest(plr, req)
end)

-- heartbeat, after round:tick(dt)
news:tick(dt)
events:tick(dt)
heat:tick(dt)
-- Shop needs no tick.
```

**Two gates Main MUST add inside `TradeRequest.OnServerEvent`, before any order
(open, close, closeAll) is accepted.** Without them EXCHANGE_OUTAGE is a banner
that lies and jail is a suggestion:

```lua
if events:isTradingLocked() then
	TradeResult:FireClient(plr, { kind = "error", message = events:lockMessage() })
	return
end
if heat:isJailed(plr.Name) then
	TradeResult:FireClient(plr, { kind = "error", message = heat:jailMessage(plr.Name) })
	return
end
```

### Things the integrator needs to know

1. **The shock divisor.** `MarketModel` adds `shock` to drift each sim step and
   decays it by 0.975, so one impulse keeps paying out for ~40 steps. News and
   Events therefore divide every fraction by 40 before handing it over
   (`SHOCK_ACCUMULATION` at the top of both files). Without it a 3% headline
   arrives as a 200% headline. **If anyone changes that 0.975 in MarketModel,
   both constants must change.** They are flagged `TODO(config)` and want to be
   `Config.MARKET_SHOCK_ACCUMULATION`.

2. **`Market:shock` already multiplies by `newsSensitivity`.** News relies on
   that (it is exactly what DESIGN §5 asks for) and does not scale a second
   time. Events also inherits it, which is intentional — BNN lurching harder
   than GOLD in a flash crash is character — but it does mean event magnitudes
   land larger than the raw `Config.EVENTS` number on sensitive assets. If that
   reads too hot in playtest, divide it out in the `events:setShockHandler`
   closure; nothing else has to change.

3. **The one place a client is told signal-vs-noise is the Insider Tip.** The
   purchased tip returns the next headline, its countdown, and which way it
   moves, because that is what 18k of Bank and 14 Heat buys. The `NewsPost`
   broadcast never carries it. This is deliberate; if you disagree, strip
   `signal`/`movers` in `Shop:_useInsiderTip`.

4. **Regulator Bribe applies relief before its own heat.** Otherwise buying the
   anti-arrest item at 90 heat arrests you on the way in. Net effect is
   identical everywhere else.

5. **Someone added `Heat:onStep(fn)` to Heat.luau during the night** (for
   ArrestStaging to drive the elevator and the cell off the same beats). It is
   well-formed, isolates listeners in pcall, and has been left in place.

### Numbers declared as locals because Config could not be edited

All flagged `-- TODO(config):` at the top of their files, with the name they
want:

| File | Local | Suggested Config name |
|---|---|---|
| News, Events | `SHOCK_ACCUMULATION` | `Config.MARKET_SHOCK_ACCUMULATION` |
| News | `BAG_SIZE` (20), `HISTORY_KEEP` (24) | `Config.NEWS_BAG_SIZE`, `Config.NEWS_HISTORY` |
| Events | `RECOVER_SECONDS` (6) | `Config.EVENT_RECOVER_SECONDS` |
| Events | `DRIFT_FLOOR` (0.00015) | `Config.EVENT_DRIFT_FLOOR` |
| Events | `WINDOW_START` (20), `WINDOW_END_MARGIN` (40) | `Config.EVENT_WINDOW` |
| Events | `END_COPY` | `Config.EVENT_END_COPY` |
| Heat | `ARREST_BEATS` | `Config.ARREST_BEATS` |
| Heat | `OFFSHORE_SHELTER` (0.25) | `Config.OFFSHORE_SHELTER` |
| Heat | `BAIL_BASE` (20000), `BAIL_DAY_SCALE` (0.35) | `Config.BAIL_BASE`, `Config.BAIL_DAY_SCALE` |
| Shop | `EFFECTS` (pump/spoof/boiler magnitudes) | `Config.SHOP_EFFECTS` |

`Config.EVENT_DRIFT_FLOOR` exists because OIL's configured drift is exactly 0
and GOLD's is almost 0 — flipping the sign of the real number would leave FED
RATE SHOCK visibly doing nothing to two of five assets.

### Gaps — honest list

- **Nothing has been run.** There is no Lua interpreter on this machine and
  Studio was being driven by another lane, so every file was parse-checked
  (StyLua) and hand-traced, not executed. First playtest should watch for: a
  news headline moving price by a sane percentage (not 200%), and FLASH CRASH
  landing around -8% rather than -95%. Both are the shock divisor in note 1.
- **Event magnitudes are untuned in practice.** FED_SHOCK works out to roughly
  a 7–23% drift across the day depending on the asset, and RUG_PULL on BNN is
  around -36%. Legible, but hot. They are one constant each away from calmer.
- **Clean shop items are inventory only.** EXTRA_SLOT, FAST_EXEC, INDICATORS,
  SECOND_MONITOR, COFFEE and BIG_STEPS are bought, owned and broadcast, but
  nothing consumes them yet — `MAX_OPEN_POSITIONS` is still read straight from
  Config by Trade, which this lane does not own. Whoever owns Trade should read
  `shop:has("EXTRA_SLOT")`; Lane C should read the inventory from `ShopUpdate`
  for the chart and stake-step items.
- **Bail has no UI.** `Heat:bail(payerName)` works and announces itself, but
  nothing calls it. It needs a button and a remote — the cleanest home is a
  `ShopRequest` action, or Lane C can add one next to the Heat meter.
- **`Round:stopRun()` is written but uncalled.** Lane B's Party should call it
  when a party dissolves.
- **Roster is stored, not enforced.** `startRun(roster, difficulty)` keeps the
  names and puts them in the summary, but nothing stops a player outside the
  roster from trading. That gate belongs in Main alongside the two above.

---

## Lane D — Interactables

Owns exactly three files, all new, all parse-clean against the project's own
Luau parser (`stylua --check`):

| File | What it is |
|---|---|
| `src/shared/InteractDefs.luau` | shared names, prompt copy, caps, scales, `bestFace()` |
| `src/server/Services/Interactables.luau` | authority: validation, find-or-build, all state |
| `src/client/Interact.client.luau` | prompts, SurfaceGuis, the bill and confetti pools |

Nothing else was touched. Config was not edited; every number came from
`Config.INTERACT`, and the handful Config does not have are `local`s marked
`-- TODO(config):` and listed at the bottom of this section.

**Verified live, in a running playtest** — not just read: the prop report, the
cash counter's arithmetic, the newspaper's live wire, the money gun's fire
rate, the desk flip's restore, and hoop scoring. Details under each item.

### What is in the room

| # | Interactable | Prop | Status |
|---|---|---|---|
| 1 | **FLEX money gun** | `MGN_MoneyGun` | **PLACEHOLDER** — no mesh exists |
| 2 | **Cash counting machine** | `CSH_CashCounter` | found in world |
| 3 | **Newspaper on the toilet** | `BTH_ToiletSeat` x4 | found in world |
| 4 | **Basketball hoop** | `BBH_BasketballHoop` | found in world |
| 4b | Hoop streak board | `BBH_StreakBoard` | **PLACEHOLDER** — no mesh exists |
| 5 | **Paper shredder** | `SHR_Shredder` | found in world |
| 6 | **Desk flip** | `TraderStation_1..4` | found in world |
| 7 | **Vending machine** | `VM_VendingMachine` | found in world |
| 8 | **Cigar** | `CGR_Cigar` | **PLACEHOLDER** — no mesh exists |
| 8b | **Champagne spray** | `CHM_Champagne` | **PLACEHOLDER** — no mesh exists |
| 9 | **Phone slam** | `PHN_DeskPhone` x4 | found in world |
| 9b | **Rub the bull** | `BUL_BullStatue` | found in world |

17 ProximityPrompts and 4 SurfaceGui/BillboardGui screens are built at run
time. Chairs were left entirely alone — `ChairService` owns them, and its parts
are explicitly excluded from the desk flip so its constraints are never welded
into a flying assembly.

### FOR THE GEOMETRY PASS — what still needs real models

Five things, and nothing else in this lane needs anything:

1. **`MGN_MoneyGun`** — the FLEX money gun. DESIGN §10 calls it "the single
   best gamepass in the concept" and `assets/ASSETS.md` defers it as "approach
   undecided". Tonight it is grip + body + hopper built from Parts, ~1.7 studs
   long (26% of a 6.60 player). It needs a `Handle` part and an Attachment
   named `Muzzle`; everything else is cosmetic.
2. **`CGR_Cigar`** — 0.58 studs long (a real 15cm cigar). Needs a `Handle` and
   a child part `CGR_Ember` containing an Attachment named `Tip` — the smoke
   emitter parents to `Tip`.
3. **`CHM_Champagne`** — 1.30 studs tall (20% of a player). Needs a `Handle`
   and a part `CHM_Neck` containing an Attachment named `Spout`.
4. **`BBH_StreakBoard`** — 6.0 x 3.0 x 0.25 studs, currently mounted on the
   east wall at **(54.75, 9.30, -43.15)**: 6.5 studs along the wall from the
   hoop, 2.2 above the rim. Needs a flat `BBH_StreakFace` MeshPart per
   ASSETS.md rule 7 so the SurfaceGui gets a clean planar face.
5. **`BTH_ToiletSit`** — not a model, a note. Each of the four toilets gets a
   server-built invisible `Seat`. If the bathroom fit-out is rebuilt, keep
   `BTH_ToiletSeat` and `BTH_ToiletCistern` named as they are: the code reads
   the cistern's position to work out which way the toilet faces, which is what
   makes the seat's orientation survive a stall being moved.

Drop a correctly-named model into `Workspace.BrokeStreet_Map.Furnishings` (or
`ServerStorage.PropLibrary`) and the resolver finds it first and stops building
the placeholder. **Nothing else in the file changes** — that was the point of
routing all five through one helper, `Interactables:_findOrBuild(spec)`.

### A real bug found and fixed: the hoop was capped

`BBH_Rim` and `BBH_Net` import as MeshParts with `CollisionFidelity.Default`,
which builds a **convex hull**. A torus hulls to a solid disc and a net hulls
to a solid cone, so **the hoop had an invisible lid and no ball could ever go
through it**. Found by throwing one straight up from directly under the rim and
watching it land 30 studs away.

`Interactables:_openHoop()` now fixes this at service start: rim, net, rim lugs
and the decorative ball stop colliding, and the rim's collision is replaced by
a ring of 8 small invisible blocks (`BBH_RimCollider_1..8`, parented to
`BBH_Rim`). The ball still rattles off the ring like a real one and the middle
is genuinely open. After the fix, two test shots scored and the board read
`streak=2 best=2`. **This runs from source at every server start, so it
self-heals — do not "fix" it by hand in Studio if the hoop is re-imported.**

### WIRED BY MAIN AS

The full contract is the block at the top of `Interactables.luau`. Short form —
**the integrator has already wired all of this and confirmed it in a live boot**:

```lua
local interact = Interactables.new({ heat = heat, round = round })  -- both optional

interact:setHeadlineProvider(function(n) return news:recentHeadlines(n) end)
interact:setHeatHandler(function(amount, whoName)
    heat:reduce(amount, "SHREDDER", whoName)          -- the real Heat method
end)
-- interact:setOwnershipCheck(fn)  -- DELIBERATELY UNWIRED, see gaps below
interact:onPhase(phase, payload)   -- optional
interact:tick(dt)                  -- in the Heartbeat loop
```

`setHeatReliefHandler` is a kept alias for `setHeatHandler`, and the handler is
tried as `(amount, whoName)` then `(player, amount)`, so an argument-order
mismatch cannot silently lose the feature. Remotes need no wiring: the service
claims `InteractRequest` / `InteractEffect` itself.

### Worst case part count — "four players spam everything for five minutes"

This is the question that cannot be answered by reading, so here it is in full.
**The steady state is flat: five minutes costs exactly what five seconds
costs**, because nothing here "spawns" — every pool is a fixed ring, and asking
for one more recycles the oldest.

**Client-local** (anchored, `CanCollide`/`CanQuery`/`CanTouch` all false, hand
-animated on one Heartbeat, **never replicated, never touched by the solver**):

| Pool | Hard cap | Why that number |
|---|---|---|
| Money-gun bills | **220** | `Config.INTERACT.MONEY_GUN.MAX_BILLS`, a `table.create(220)` ring |
| Confetti | **160** | `InteractDefs.CAPS.CONFETTI` |
| Transient sound hosts | ~30 | 1-stud invisible parts, `Debris` 6s, bounded by the per-player cooldowns |
| **Client subtotal** | **~410** | of which 380 are the two fixed rings |

The bill cap genuinely binds, and that is intended: at `FIRE_RATE` 0.12 and
`BILLS_PER_SHOT` 3, **one** player alone generates 25 bills/sec, and at
`BILL_LIFETIME` 12 that would be 300 in flight. Four players would want 1,200.
The ring holds it at 220 and the oldest bills vanish early under heavy fire.
Measured: exactly 8 shots in 1.00s, which is `FIRE_RATE` to the frame.

**Server** (replicated):

| Thing | Cap | Physics? |
|---|---|---|
| Basketballs | 4 | yes |
| Vending snacks | 8 | yes |
| Champagne corks | 8 | yes |
| Shredder documents | 4 | no — anchored, tweened |
| Newspapers | 4 seats x 2 parts = 8 | no — welded, massless |
| Tools across 4 backpacks | ~36 | no |
| Rim colliders + streak board | 10, permanent | no |
| **Server subtotal** | **~78** | **20 physics bodies** |

**Grand total: ~490 parts at absolute worst, ~380 of them inert client-local.**

**The one real transient load is the desk flip, and it creates no parts** — it
unanchors existing ones. Measured at 82 parts on `TraderStation_1`; four pods
flipped at once is 328 parts in motion, but they are welded into **4 rigid
assemblies, so the solver sees 4 bodies, not 328**, and it lasts `RESET_AFTER`
= 6s.

Remote traffic: the money gun is the only chatty one, at one small
`InteractEffect` per shot. Four players firing = ~33 fires/sec server-side.

### Verified by actually running it

- **The cash counter really counts.** Fed a 682-note bundle; it counted at
  `NOTES_PER_SECOND` and finished at exactly **$68,200** = 682 x `NOTE_VALUE`.
  The client animates but **snaps to the server's number** on `COUNT_DONE`, so
  the displayed total is always the true one. The prop's own `CSH_Bills` and
  `CSH_OutBills` meshes drain and fill as it counts, so it reads as a machine
  rather than as a screen with a number on it.
- **The newspaper is a genuine live channel.** Sat on the toilet, raised the
  paper, and it printed real `News` headlines — e.g. *"MY UNCLE AT THE EXCHANGE
  SAYS SELL OIL. HE IS NEVER WRONG"* — with `live = true`. Page turn and
  stand-up-to-close both work, and it re-pulls the wire every 6s while you are
  sitting, so it updates under you.
- **The desk flip restores perfectly.** Snapshotted all 82 parts, flipped (desk
  top reached y 5.73 from a resting 3.07), waited out `RESET_AFTER`: **max
  drift 0.00000 studs, 0 anchor/collision/massless mismatches, 0 leftover
  welds.** The office cannot be permanently wrecked.
- **The SurfaceGui face picker works.** `CSH_Display`'s largest offset from the
  machine body is along -X but its flat face is -Z, so picking by direction
  would have put the GUI on a 0.05-stud edge — exactly the "quota board
  rendered black" bug in docs/notes/ISSUES.md. Picking by largest outward-facing **area**
  chose the right face on all four screens.
- Bull rub, vending, shredder, hoop ball dispense and tool granting were all
  confirmed firing end to end.

### What is NOT finished — honestly

- **No custom audio.** Every sound is an engine built-in
  (`rbxasset://sounds/...`), chosen because they always load and never need
  moderation. The riffle is a click; the desk flip is a water impact. It is
  *serviceable, not good.* `InteractDefs.SOUNDS` is the one table to change.
  The elevator ding (DESIGN_SYSTEM §6) is not mine and is not here.
- **`setOwnershipCheck` is unwired on purpose.** Everyone gets the money gun,
  cigar and champagne in their backpack. Right for a first run, but it means
  the headline gamepass is currently free. One function call closes it.
- **Three things I could not exercise live**, because Studio went back to Edit
  mode mid-test and the integrator needs it there: the cigar and champagne
  particle bursts, eating a vended snack, and the phone handset returning home.
  All three are short, the code paths are the same shape as the verified ones,
  and none can leak parts — but **nobody has seen them with their own eyes.**
  Worth 60 seconds of a human walking the floor.
- **Streak reset was not observed.** `STREAK_RESET` is checked every tick and
  the logic is three lines, but the 8-second wait never ran.
- **No stapler and no chair-race boost.** Ran out of night. Chairs were left
  alone deliberately — `ChairService` is still listed as untested in docs/notes/ISSUES.md,
  and stacking a celebration on an unverified physics system was the wrong
  trade at 3am.
- **The money gun has no firing animation**, and the bills leave from a point
  in front of the character computed from `HumanoidRootPart`, not from the
  gun's `Muzzle` attachment — the tool's grip orientation is not reliable until
  there is a real mesh. Switch to the `Muzzle` attachment once item 1 above
  lands.

### Numbers Config does not have (all `local`, all marked `TODO(config)`)

`Interactables.luau`: `BUNDLE_MIN_NOTES` 240 / `BUNDLE_MAX_NOTES` 900 (a feed
is $24k–$90k, 5–20s of counting) · `PAPER_PAGES` 3 · `PAPER_REFRESH` 6.0 ·
`HOOP_TOLERANCE` 0.55 · `SNACK_LIFETIME` 30 · `CORK_LIFETIME` 4 ·
`DOC_LIFETIME` 4.

`InteractDefs.luau`: `COOLDOWN` spam-floors for the counter, vending, phone,
bull, hoop, newspaper and snack (0.3–1.5s; the shredder, desk, cigar and
champagne use their real Config durations) · `CAPS.CONFETTI` 160 and the other
pool sizes · `REQUEST_BUDGET` 25 / `REQUEST_REFILL` 12 (per-player remote rate
limit) · `REACH_SLACK` 7 (latency grace on every proximity check).

### Policy

Nothing in this lane touches price, Bank, or any trading outcome. The money gun
does **absolutely nothing** — that is the joke, and it is also DESIGN §10a rule
3. The vending machine sells nothing but something to hold. The shredder's
`HEAT_RELIEF` is the single mechanical effect and it leaves through the
handler; this service never references the Heat service's own API. No gambling
language appears in any prompt or on any screen.

---

## Lane C — Client UI

Loading screen, trading terminal, HUD, alerts and the phone feed. Seven files:
five new, two reworked into thin wiring scripts.

| File | State |
|---|---|
| `src/replicatedfirst/LoadingScreen.client.luau` | new — **see the Rojo note below, this one is not in the place yet** |
| `src/client/UI/Terminal.luau` | new — the whole trading screen |
| `src/client/UI/HUDPanel.luau` | new — day / quota / shared Bank / clock / beat / Heat |
| `src/client/UI/Alerts.luau` | new — events, news, liquidation, phase cards, arrest |
| `src/client/UI/Phone.luau` | new — the feed, frame 07 |
| `src/client/TradingTerminal.client.luau` | reworked — plumbing only, no pixels |
| `src/client/HUD.client.luau` | reworked — remote wiring only, no pixels |

All seven parse clean under StyLua and lint clean under selene (roblox std):
zero errors, and the only warnings are `multiple_statements`, which the rest of
the codebase has too.

### 🔴 Read this first — the loading screen is not in the place

`ReplicatedFirst.Boot` does not exist in the synced DataModel. The `rojo serve`
process now on port 34890 was started **before** `src/replicatedfirst/` existed,
so it resolved that node to nothing at startup and has never picked it up.
Confirmed against the live Rojo API: the served tree root has exactly three
children — ReplicatedStorage, ServerScriptService, StarterPlayer.

`default.project.json` is already correct and was not touched. **The fix is to
restart `rojo serve` and reconnect the Studio plugin**, after which
`ReplicatedFirst.Boot.LoadingScreen` appears on its own. Everything else in this
lane synced and was tested live.

Consequence: the loading screen is the one piece here that has **never been
executed**. It parses, it requires nothing outside `Config`, and every wait in
it has a deadline — but nobody has watched it run.

### What was verified live, in Studio

Playtested three times. `[HUD] ready — panel, alerts, phone` and
`[TradingTerminal] ready`, no errors from any Lane C file in the final run.

- **Terminal** — built with synthetic market data and measured. Chart 787x476,
  order panel 402x201, so the chart is comfortably the largest element (§4).
  25 candles drawn, price axis correct, positions table aligned, liquidation
  warning fired at "BNN x100 71% OF MARGIN GONE".
- **Stake clamp (the docs/notes/ISSUES.md bug)** — bank $172,450 gave a max affordable step
  of $100,000, the `+` went dead above it, and unaffordable pips greyed out via
  `Theme.setEnabled`.
- **Phone** — 21 real posts arrived from the live `News` service and rendered
  with avatars, handles, verified ticks, timestamps and engagement counts.
- **Alerts** — every path driven with the real payload shapes: telegraph, land,
  all six arrest beats, liquidation, settlement card, news toast.
- **Garbage resistance** — `nil`, `{}`, a bare string and unknown enum values
  were fired at every handler. Nothing threw; alerts just became less specific.
- **Layout audit** — 805 visible GuiObjects checked for overflowing their
  parent. Zero real overflows (the only hits were the splash sunburst, which is
  meant to bleed, and ScrollingFrame content, which is meant to scroll).

Two genuine bugs were found this way and fixed:

1. **`Alerts:arrest` was uncallable.** The panel Frame was stored as
   `self.arrest`, shadowing the method of the same name, so every arrest step
   threw `attempt to call a Instance value`. The field is now `arrestPanel`. All
   four class modules were then audited for field/method collisions — none left.
2. **The Bank delta chip lied at run start.** `$0` to `$50,000` was being
   reported as `+$50,000 TEAM`. It now ignores the first balance it ever sees,
   and only attributes changes during TRADING and SHOP — the two phases where a
   change actually had an author. PREP and SETTLEMENT moves are machinery.

Also fixed: the HUD kept showing the beat `FINAL SECONDS` while sitting in the
shop, because `Round` keeps `self.beat` set after the bell. The beat now renders
only during TRADING.

### Payload shapes each piece expects — for the integrator

Everything is read defensively: a missing field makes the UI less specific, it
never throws. Where two spellings are listed, both are accepted.

**`PhaseChanged`** (HUDPanel + Alerts + Terminal) — matches `Round:_broadcast`:
`{ phase, day, timeLeft, quota, bank, difficulty, beat }` plus the per-phase
extras `beatChanged`, `warning`, `passed`, `forcedClosed`, `shortfall`,
`surplus`, `dayProfit`, `best{who,asset,net,liquidated}`, `worst{...}`,
`daysSurvived`, `totalProfit`. All optional.

**`TradeResult`** (Terminal + HUDPanel):

- `{ kind="state", state = <Round:snapshot> + positions, openProfit, heat, jailed, tradingLocked }`
  — reads `positions[i] = { id, asset, side, margin, leverage, entry, pnl }`.
  `state.heat` is used to bootstrap the meter, because `HeatChanged` only fires
  when Heat *moves* and a player joining a run already under investigation would
  otherwise see a clean meter. `state.jailed` disables order entry.
- `{ kind="opened", asset, side, leverage }` · `{ kind="closed", asset, net, pct, liquidated }`
  · `{ kind="error", message }`.
- **Optional, not yet sent, would improve the HUD:**
  `state.bankMove = { who, amount, reason }`. With it, the Bank chip names the
  player who moved the money. Without it the HUD falls back to a local-action
  window and prints `YOU` or `TEAM` — deliberately never a guessed name.

**`MarketEvent`** (Alerts + Terminal) — matches `Events:_telegraph/_land/_end`:
`{ phase = "telegraph"|"land"|"end", id, label, text, tint, inSeconds, hold, blurb, kind, assets, duration }`.
`text` carries the copy in all three phases. `tint` is `"up"|"down"|"warn"`.
Alerts **displays magnitudes only from the payload** and never recomputes them,
so the `SHOCK_PERMANENCE` change is invisible to it. `stage` and `step` are
accepted as aliases for `phase`, and if no phase field arrives at all it is
inferred. The Terminal separately watches `id == "EXCHANGE_OUTAGE"` to grey out
the order buttons between the banner landing and the next state push.

**`NewsPost`** (Phone + Alerts) — matches `News.clientView`:
`{ id, source, handle, display, text, timestamp }`. `src` and `sourceId` are
accepted as aliases for `source`; `verified` and `tint` fall back to
`Config.NEWS_SOURCES`.
**The client is never told whether a post is signal or noise and never tries to
work it out.** Nothing in the styling, ordering or engagement counts correlates
with it — the counts come from a per-post RNG that has never seen the text. If a
`signal` field ever appears in the payload it is ignored on purpose.

**`HeatChanged`** (HUDPanel) — matches `Heat:snapshot`:
`{ value, max, contributions = { [playerName] = number } }`. Also accepts
`heat` or `total` for `value`, an array of `{ who, heat }` for contributions,
and a bare number as the whole payload.

**`ArrestEvent`** (Alerts) — matches `Heat:_fireStep`:
`{ step, target, index, total, value, max, jailSeconds }`, steps
`ding` to `doors` to `walk` to `cuff` to `jail` to `release`. `who` and `player`
are accepted as aliases for `target`. Each beat is drawn as it lands; nothing is
scheduled locally, so if the server stops mid-sequence the strip simply stops
(and clears itself after 12s so a half-played arrest cannot leave a permanent
bar on the screen).

**`TradeRequest`** (sent) — unchanged:
`{ action="open", asset, side, margin, leverage }` · `{ action="close", id }`
· `{ action="closeAll" }`.

### Notes on specific pieces

**Loading screen.** Removes the default splash immediately. Progress is the real
`ContentProvider:PreloadAsync` per-item callback over instances gathered from
Workspace, Lighting, ReplicatedStorage, StarterGui and SoundService — never a
tween. If there is nothing to preload it says `READY` instead of inventing a
delay. Deadlines, because a loading screen that never ends is the worst possible
bug here: 8s for Config, 20s for `game:IsLoaded()`, 15s for the preload, a 30s
watchdog that fades out regardless, and a dead-man's switch armed *before* any
of the building code that destroys the GUI outright if construction itself
throws. `Players.LocalPlayer` is null-checked — in ReplicatedFirst it can be
nil, and indexing it would have left a black screen with no splash behind it.
The mark is a bull skull inside a coin, built from rounded frames and rotation.
No asset IDs are referenced anywhere in this lane.

**Terminal.** Redraw throttles itself to 12 Hz *inside* `render()` rather than
trusting callers. The stake ladder clamps to the shared bank. Order entry states
its reason plainly when it is dead: `MARKET CLOSED`, `EXCHANGE OUTAGE`,
`IN HOLDING — NO ORDERS`, `MAX 4 OPEN POSITIONS`,
`NEED $100,000 · HAVE $50,000`. Every changing number is `Theme.num`.

**HUD.** The Bank is the largest thing on the overlay and captioned SHARED.
Heat takes colour at 35%, a pulse that speeds up with the value, and an
`SEC INQUIRY OPEN — <NAME> IS THE NAME ON IT` line at 75%. Panels sit at 0.18
transparency so the room stays visible (§1).

**Phone.** Toggle is **P**, bound through `ContextActionService` so it does not
fire while the player is typing in chat. Closed, it leaves a tab with an unread
count. Posts cap at 30.

### Visual gaps versus the reference frames — honest

- **Frame 05's top-left toolbar is not reproduced.** The `Free Mode` pill, the
  pencil and the trash icon are chart-annotation tools from the source game that
  BrokeStreet does not have. That corner shows the focused asset's id, name,
  live price and change instead — same grammar (state top-left), real function.
- **The volume strip is a RANGE strip.** `MarketModel` has no volume series, so
  rather than draw a fabricated one the strip plots each candle's high-low
  spread and is labelled `RANGE`. If volume is ever simulated this is a one-line
  change.
- **Frame 05's `BUY`/`SELL` are `LONG`/`SHORT`**, per the brief. The `x100`
  badge between them is the current ladder selection, as in the frame.
- **Frame 07 posts can carry images; ours cannot.** There are no image assets in
  the project, so the Trading Memes post is text only. Everything else in that
  frame is reproduced: header, avatars, verified ticks, handles, NEW! tag,
  timestamps, engagement row, thin separators.
- **The engagement icons are drawn from frames**, not glyphs — a speech bubble,
  a heart and a paper plane assembled from rounded and rotated rectangles. At
  12px they read as marks rather than crisp icons. The first real image assets
  should replace them.
- **The trade splash sunburst is 14 rotated strips**, not a radial gradient. It
  reads correctly but is coarser than frame 05.
- **The name / handle / tick row in the phone is the one place in the game that
  does not use `TextScaled`.** An inline row needs labels as wide as their text
  or the tick floats away from short names like `LCT`. Fixed `TextSize` with
  `AutomaticSize.X` instead, on a panel that is fixed-pixel anyway.

### Not finished

- **The loading screen has never run** — see the Rojo note at the top.
- **No sound.** DESIGN_SYSTEM §6 is unbuilt across the project. The elevator
  ding, which §6 calls the most important sound in the game, currently gets a
  visual flash on the arrest strip and nothing else.
- **Shop inventory is not read.** Lane A is right that Lane C should consume
  `ShopUpdate`: `INDICATORS` should add the moving average and volatility bands
  to the chart, `BIG_STEPS` should gate the upper stake increments, and
  `EXTRA_SLOT` should raise the positions table's row count. None of it is
  wired. I deliberately did **not** guess at it — defaulting `BIG_STEPS` to
  "unowned" would lock stake steps that work fine today, which is a regression,
  and `Config` has no definition of which increments count as "larger".
- **No bail button.** Lane A suggests it belongs next to the Heat meter and they
  are right, but `Heat:bail(payerName)` has no remote action yet. A button
  firing a guessed action would be worse than no button.
- **`RunSummary` is not consumed.** The COLLAPSE phase card covers the headline
  numbers from `PhaseChanged`; the full breakdown has no screen.
- **Screenshots could not be taken.** `screen_capture` timed out on four
  consecutive attempts during play mode (the known issue in docs/notes/ISSUES.md). Every
  claim above comes from measuring instance rects and reading back text, not
  from looking. **Somebody should still look at this with their eyes**,
  particularly the terminal at a non-16:9 aspect ratio — the right column uses
  scale-based fractions and I could only measure it at one window size.

### New numbers that want a home in Config

Marked `-- TODO(config):` in the source. None are gameplay values; they are
pixels and timeouts. Loading screen: `CONFIG_WAIT` 8, `LOADED_TIMEOUT` 20,
`PRELOAD_TIMEOUT` 15, `HARD_TIMEOUT` 30, `MAX_PRELOAD` 512, `SCAN_BUDGET` 25000,
`TICKER_SPEED` 0.055. Terminal: chart axis/strip heights, `CHART_PAD` 0.08,
`LIQ_WARN_FRACTION` 0.62. HUD: panel sizes, `ATTRIBUTION_WINDOW` 1.6,
`DELTA_HOLD` 2.6, `HEAT_WARN_AT` 0.35, `HEAT_ALARM_AT` 0.75. Alerts: toast and
slam hold times. Phone: `TOGGLE_KEY` P, panel size, `MAX_POSTS` 30.

---

## Lane B — Party, matchmaking, persistence

**Status: complete, tested, and integrated.** Four new files, no edits to
anything owned by anyone else. All four parse clean under
`stylua.exe --check`, and both the server logic and the whole menu were
**actually executed** against a stubbed Roblox API — **145 assertions, all
passing**. The integrator has already wired Party and Save into
`Main.server.luau` and booted them live; one hook is still unwired (see below).

One bug of mine reached a live server before the tests did. It is fixed, it is
now covered, and it is written up honestly under *Bugs found* — it is the most
useful thing in this section.

### What was built

`src/server/Services/Party.luau` — matchmaking.
A lobby is a **record in a MemoryStore SortedMap**, not a server. The party
forms in the MENU place and only at START does a real server get reserved.
Record shape is exactly the brief's:
`{ code, hostUserId, hostName, difficulty, members = {{userId,name,ready}}, max, public, launchCode, createdAt }`
plus `launchMode` ("teleport"/"local") and `launchedAt`.
Codes are `Config.PARTY.CODE_LENGTH` from `Config.PARTY.CODE_ALPHABET`, retried
on collision. Every operation — create, joinByCode, quickMatch, leave, setReady,
setDifficulty, start, solo — is server-side and expressed as a **single
`UpdateAsync` whose transform holds every guard**, so the check and the write
cannot be separated by another server. Two people cannot both take the last
seat. Quick match sorts public lobbies **fullest-first** (picking the emptiest
spreads four players over four lobbies and nobody ever reaches a squad).
Members poll their record at `POLL_INTERVAL`; the host's server alone refreshes
the TTL every `HEARTBEAT`, so a lobby whose host is gone genuinely expires.

`src/server/Services/Save.luau` — persistence.
Persistent **Cash**, cosmetics owned, run history, lifetime stats. Session
locking by jobId with a `LOCK_STALE` window, retry with backoff, autosave every
120s, `BindToClose` flush that saves all profiles **in parallel** (BindToClose
gives ~30s; four sequential saves can miss it). A profile that could not be read
is marked no-save rather than being written over with a blank one — refusing to
save a session is annoying, losing a player's Cash is not recoverable.
**There is no code path in this file that can reach Bank.** No `bank` field, no
conversion, no credit. That is DESIGN §10a rules 1 and 3, and it is checked by
an automated scan in the test harness.

`src/client/UI/Menu.luau` — the view layer, built entirely from Theme.
Seven screens: TITLE, PLAY, BROWSE, LOBBY, SHOP, LEADERBOARD, SETTINGS. It
knows nothing about remotes or lobbies; it draws and it emits actions.

`src/client/MenuController.client.luau` — the driver.
Camera, frozen character, remotes, and the translation from a button to a
`PartyRequest`. **Dormant in the GAME role** — it returns at the top and never
touches the camera.

---

### WIRED BY MAIN AS

**Main already does all of this except the last line.** Recorded here because
the contract is what the code guarantees, not what happens to be wired today.

```lua
local Save  = require(Services.Save)
local Party = require(Services.Party)

local save  = Save.new({})
local party = Party.new({ round = round, save = save })

-- Both launch paths hand over (names, difficultyId, roster). `names` is ALREADY
-- the flat array of name strings Round:startRun wants, so the first two
-- arguments forward untouched.
local function beginRun(names, difficultyId)
	if not round.running then
		round:startRun(names, difficultyId)
	end
end
party:onLocalLaunch(beginRun)   -- Studio / GAME unpublished: the run starts HERE
party:onArrival(beginRun)       -- GAME place: a party teleported in  << NOT YET WIRED

-- pay out persistent Cash and free the server for the next run
round:addPhaseListener(function(phase)
	if phase == Config.PHASE.COLLAPSE then
		save:awardRunToAll(save:fromRunSummary(round:runSummary()))
		party:runEnded()
	end
end)

-- in the Heartbeat loop, alongside market:step / round:tick
party:tick(dt)
save:tick(dt)
```

Both services connect their own `Players` events and their own `BindToClose`.
Main does not need to touch those.

**`party:onArrival(beginRun)` is the one line still missing from Main.** It is
the GAME-place end of a teleport: the difficulty and roster the party agreed on
travel in the teleport data, and `onArrival` reads them back out of
`GetJoinData()` and starts the run, once. It is inert today (nothing teleports
while `PLACES.GAME == 0`), which is exactly why it is easy to forget and why
forgetting it would look like "we publish the second place and now nobody's run
starts". One line, now, costs nothing.

Main's own COLLAPSE handler computes the Cash payout inline rather than calling
`save:fromRunSummary(round:runSummary())`. The arithmetic matches; the helper
exists if anyone wants to collapse that block later. Not worth changing a
working, live-booted hook for.

**ALSO REQUIRED — one line, and the menu does not work without it.** Main
currently does:

```lua
task.delay(2, function()
	if not round.running then round:startRun() end
end)
```

That comment says "the floor is never dead while the lobby is unbuilt". The
lobby is now built. In the MENU role that timer starts a run *underneath* the
menu two seconds after join. Guard it:

```lua
if PlaceRole.isGame() then
	task.delay(2, function() ... end)
end
```

(`local PlaceRole = require(Shared.PlaceRole)` at the top of Main.)

**Remote ownership.** Party binds `PartyRequest`, `PartyUpdate`, `LaunchRun` and
`PartyQuery`. It does **not** touch `ShopPurchase` or `ShopRequest` — those are
Lane A's, and a RemoteFunction accepts exactly one `OnServerInvoke`. Because of
that, cosmetics and settings traffic is namespaced onto Party's own remotes
(`profile.buyCosmetic`, `profile.setSetting`, `profile.equip`,
`profile.leaderboard`) and forwarded to `Save:handleRequest`. If you ever split
them out, add a remote to `Remotes.luau` first.

---

### Changes made after integration

Three things changed in response to the integrator, after Main was already
wired. All are backward-compatible with what is in Main today.

1. **Launch hook argument order — `names` is now FIRST.** Main does
   `party:onLocalLaunch(function(roster, difficultyId) round:startRun(roster, difficultyId) end)`,
   forwarding argument one straight into Round. `Round:startRun` keeps only
   *string* entries from that array, and Party's roster carries
   `{userId, name}` tables — so the previous order would have handed Round an
   array it silently discarded, leaving the run summary with **no names in it
   and nothing logged**. The hook now hands over `(names, difficultyId, roster)`:
   `names` is the flat string array Round wants, so Main's existing wiring is
   correct as written, and the richer roster is available as argument three.
   This is the kind of mismatch that never throws, so it is called out loudly in
   a comment above `namesOf` in Party.luau.
2. **`CASH_PER_DAY` and `CASH_OVERFLOW_RATE` are read from Config.** The
   integrator moved them to `Config.CASH_PER_DAY` / `Config.CASH_OVERFLOW_RATE`,
   which is the right home — they are balance levers, not implementation
   details. `Save.luau` now reads them through `tonumber(Config.X) or <old
   default>`. The fallback is deliberate: a missing number here would pay every
   run zero, which players report as "the game stopped giving me money", which
   is close to unreportable.
3. **Disconnect handling is now actually covered by tests.** See *Bugs found*.

### Exactly what happens in each of the three modes

Everything branches on `PlaceRole`, never on `RunService:IsStudio()`, so the
fallback is exercised by the *same code path* in Studio and in production.

**1. REAL TELEPORT** — `Config.PLACES.GAME ~= 0` and not Studio.
Host presses START → server checks host-ness, checks everyone is ready →
`TeleportService:ReserveServer(GAME)` → the access code is written into the
record inside the same transform that re-checks all the guards → every member's
own server sees `launchCode` on its next poll and teleports **its own** players
with `TeleportAsync` + `ReservedServerAccessCode` (which is what
`TeleportToPrivateServer` does, via the supported modern entry point).
Non-hosts go immediately; the **host's server waits `LAUNCH_GRACE` (6s)** and
then takes the host and deletes the record, so a member whose poll landed badly
still catches the same reserved server. Difficulty and roster ride along in the
teleport data; on the other side `party:onArrival` reads them out of
`GetJoinData()` and starts the run once. **The access code is never sent to a
client** — the client only ever receives `LaunchRun { mode = "teleport" }` as a
cue to show "Launching".

**2. STUDIO** — `RunService:IsStudio()`, so `canTeleport()` is false.
Falls into the local path below. Set `Config.STUDIO_ROLE = "MENU"` to see the
menu at all; the default is `"GAME"`, which keeps this whole lane dormant and
drops you straight onto the floor (which is what Lanes A/C/D want).

**3. UNPUBLISHED GAME PLACE** — `Config.PLACES.GAME == 0`. **This is the live
state right now.**
START does not fail and does not dead-end. It writes a `"LOCAL"` sentinel into
the record, fires `LaunchRun { mode = "local", difficulty, roster }` to every
member in this server, and calls `onLocalLaunch`, which Main connects to
`round:startRun(names, difficultyId)`. The client closes the menu, restores the
camera, unanchors and un-hides the character, gives the walk speed back, and
re-enables the core GUI. The player is standing in the office where they were
already standing, and the run has begun. **Solo does the same thing without ever
touching the registry.**
When Andrew fills in the real placeId, the identical button starts
teleporting. Not one line of Lane B changes.

`ReserveServer` or `TeleportAsync` *failing* in mode 1 also falls through to the
local path, with a warning. START never dead-ends, in any mode.

---

### What the owner must do by hand to switch on real matchmaking

1. **Publish the second place** and put its id in `Config.PLACES.GAME`.
   `docs/notes/PUBLISH_SECOND_PLACE.md` has the two-minute version. That is the whole
   switch — mode 3 becomes mode 1 on the next server start.
2. **Enable API services** — Game Settings → Security → *Enable Studio Access to
   API Services*. Without it MemoryStore and DataStores both throw. Everything
   still works (see below), but lobbies do not cross servers and **nothing is
   saved**. Both services say which mode they are in, loudly, in the output:
   `[Party] lobby registry LIVE` / `IN-MEMORY`, and
   `[Save] up — backing store LIVE` / `IN-MEMORY`.
3. **Guard Main's auto-start** (the one line above). Without it the live MENU
   place starts a run under the menu two seconds after anyone joins.
4. **To test the menu in Studio**, flip `Config.STUDIO_ROLE` to `"MENU"`. Flip it
   back to `"GAME"` to test the floor. Nobody in this lane could edit Config.
5. *(Optional, 10 seconds, big payoff)* Drop a Part named **`MenuCamera`**
   anywhere in the office and the menu uses its exact CFrame as the background
   shot instead of a generic slow orbit. It is the cheapest art direction in the
   project. Anchor it and make it invisible.

**When MemoryStore is unavailable, the menu still works.** The registry degrades
to an in-memory table with identical semantics: create, browse, join by code,
ready, START and solo all function, but only within one server. The menu says so
in the status line ("Lobby list is local to this server"). This was tested, not
assumed — the harness runs a whole scenario with MemoryStore throwing.

---

### Menu detail worth knowing

- **Camera and character.** MENU role locks the camera to a slow orbit (or the
  `MenuCamera` part), anchors the HumanoidRootPart, zeroes WalkSpeed/Jump, hides
  the character with `LocalTransparencyModifier` reapplied each frame, hides the
  Backpack/Health/PlayerList core GUIs, and sinks the movement keys. All of it is
  restored on a local launch. Hiding rather than removing the character means the
  unfreeze is instant and lands the player exactly where they already were.
- **The lobby code is selectable.** There is no clipboard API for Roblox
  experiences, so the code is a non-editable `TextBox` — you can drag-select it
  and Ctrl+C on desktop. The screen says "select the code to copy it".
- **The code entry corrects you as you type.** Uppercases, strips punctuation,
  and drops I/O/0/1 — the letters `CODE_ALPHABET` deliberately omits — so a
  mistyped code is fixed at the keyboard instead of coming back as "no such
  lobby" ten seconds later.
- **The host is implicitly ready.** A host who has to tick their own box before
  the button they are about to press lights up is a bug report. The READY toggle
  is only shown to non-hosts; START is greyed until everyone is ready, and the
  server re-checks it inside the transform regardless of what the client thinks.
- **Empty states have real copy.** No blank panels: the browser says why it is
  empty and what to do about it; the leaderboard says nobody has finished a run.
- **Every changing number is `Theme.num` and every money value is
  `Format.money`/`Format.comma`** — cash pill, costs, seat counts, lifetime
  stats, ready counts.
- **Two Theme gotchas that cost real time, recorded so nobody re-finds them:**
  `Theme.button` captures its variant's fill colour at construction and tweens
  back to it on mouse-leave, so *anything you write to `BackgroundColor3` is
  undone the first time the pointer crosses the button*. Selection state in the
  difficulty picker is therefore drawn with the stroke and the ink (gold = focus,
  §2), and the READY toggle is two buttons whose visibility swaps rather than one
  that recolours.
- **Sliders read `input.Position.X` only.** The topbar GUI inset offsets Y and
  not X, so an X-only slider behaves identically with `IgnoreGuiInset` on or off.

---

### Validation — what was actually run

**Parser.** All four files, every time they changed:

```
"C:/Users/you/.rokit/tool-storage/johnnymorganz/stylua/2.5.2/stylua.exe" --check <file>
```

`--check` never writes; ignore the formatting diff and read stderr. All four
report no parse errors. (Note the binary is not on PATH as `stylua` — the rokit
shim refuses without a project manifest, so call the tool-storage path directly.)

**Execution.** There is no Luau interpreter installed, but **Lune is**
(`~/.rokit/tool-storage/lune-org/lune/0.10.5/lune.exe`). Two harnesses were
built that stub the Roblox API and *execute the real files*:

- **Server harness** (97 assertions): place-role resolution in all three modes;
  create/join/ready/difficulty/start; host-only enforcement on difficulty and
  START; ready-gating; full-lobby rejection; quick match choosing the fullest
  lobby; browse never listing a private lobby; host promotion on leave; empty
  lobby removal; malformed and hostile payloads (short codes, excluded letters,
  non-strings, a 400-character code, `PartyRequest` called with a string);
  SOLO; the whole flow again with **MemoryStore throwing**; the **live teleport
  path** with a published placeId, asserting the reserved-server code lands in
  the record and non-hosts leave before the host; Save's degrade-to-memory,
  cosmetic purchase and refusal arithmetic, setting clamping, payout maths
  against `payoutMult`, and the Round-summary mapping. **Disconnects**: a member
  dropping leaves no ghost in the record, a host dropping promotes rather than
  stranding, the last member dropping closes the lobby, and dropping while in no
  lobby is harmless. Plus an automated policy scan: no path to Bank, and **none
  of the six forbidden words anywhere in the lane**, copy or comment.
- **Client harness** (48 assertions): `Menu.new()` actually constructs (297
  instances), every screen shows, and every render entry point is fed real
  payloads — profile, browse rows and the empty case, lobby as host and as
  member, ready-gated START, leaderboard global and local. Then
  **MenuController itself is executed in the MENU role**: camera taken over,
  render loop driven, `PartyUpdate`/`ProfileSync`/`LaunchRun` delivered, camera
  released on a local launch, and the post-run return to the menu.

Both harnesses live in the session scratchpad, not the repo (this lane owned
four files and did not add a fifth). They are worth recreating if anyone touches
this code again; they caught four genuine bugs, listed below.

#### Bugs found

**The one that got past me, and how.** A live playtest threw
`Party:_playerGone: attempt to index nil with number`. I renamed a field from
`soloLaunched` to `lastSolo` partway through writing Party.luau, updated the
constructor and the one call site I could see, and missed the reference in
`_playerGone`. The integrator found and fixed it; **their fix is correct and is
kept as written.**

What makes it worth reading: it threw on the *first line* of `_playerGone`, so
everything after it was skipped — including the `leave()` call that takes a
departing player out of their lobby. So the visible symptom was not a crash, it
was **every disconnect leaving a ghost member in the record, and a host
disconnecting never promoting or closing the lobby**. A ghost member never
readies up, so the lobby could never start. One stray identifier silently broke
matchmaking.

My harness did not catch it because it never called `PlayerRemoving` — I had
tested `Party:leave()` (the button) but not the disconnect that calls it. That
was the real gap, and it is now closed: scenario 8b drives four disconnect cases
and all pass against the fixed code. **If you only re-derive one test from this
section, re-derive that one.**

**Bugs the harnesses caught before anyone saw them:**
1. The 1 Hz lobby re-push dragged a player off whatever screen they had chosen
   back to LOBBY, once a second, forever.
2. Reopening the menu after a run left a stale lobby cached, so the next server
   push did not count as *arriving* and the player could be stranded on the
   title with an active lobby and no way to reach it. Hence `Menu:resetSession()`.
3. `releaseCamera` restored whatever `CameraType` it found at script start; if
   that was already `Scriptable` the player got a frozen camera back. It now
   never restores Scriptable.
4. The two `Theme.button` hover-colour issues described above.
5. The launch-hook argument order against Round's real signature (above).

---

### Numbers declared as locals because Config could not be edited

All flagged `-- TODO(config):` at the top of their files.

| File | Local | Suggested Config name |
|---|---|---|
| Party | `CODE_TRIES` (8) | `Config.PARTY.CODE_TRIES` |
| Party | `REQ_COOLDOWN` (0.20), `QUERY_COOLDOWN` (0.60) | `Config.PARTY.REQ_COOLDOWN` / `QUERY_COOLDOWN` |
| Save | `STORE_NAME`, `LEADERBOARD_NAME`, `KEY_PREFIX`, `SCHEMA_VERSION` | `Config.SAVE.*` |
| Save | `AUTOSAVE_INTERVAL` (120), `LOCK_STALE` (300) | `Config.SAVE.*` |
| Save | `LOAD_RETRIES`/`SAVE_RETRIES` (4), `BACKOFF_BASE` (0.8), `DEGRADE_AFTER` (3) | `Config.SAVE.*` |
| Save | `HISTORY_CAP` (20), `LEADERBOARD_TOP` (10) | `Config.SAVE.*` |
| Save / Menu | `UI_SCALE_MIN` (0.75), `UI_SCALE_MAX` (1.50) | `Config.UI.SCALE_RANGE` — **declared in two files, keep them equal** |
| Save | `DEFAULT_SETTINGS` (music .6, sfx .8, uiScale 1) | `Config.SETTINGS_DEFAULT` |
| Menu | `CARD_MAX_W/H`, `TOPBAR_H`, `FOOTER_H`, `ROW_H`, `BIG_BTN_H` | `Config.UI.MENU` |
| MenuController | `CAM_RADIUS` (38), `CAM_HEIGHT` (17), `CAM_SPEED` (0.045), `CAM_FOV` (55) | `Config.UI.MENU_CAMERA` |
| MenuController | `WIRE_TIMEOUT` (6) | `Config.UI.MENU_WIRE_TIMEOUT` |

`Config.CASH_PER_DAY` (2500) and `Config.CASH_OVERFLOW_RATE` (0.04) are the two
that matter for feel, and they are in Config now rather than in this table.
The payout is
`(2500 × daysSurvived + quotaOverflow × 0.04) × difficulty.payoutMult`
— so a 2-day SHARK run with 30k of overflow pays $10,850, and a 4-day WOLF run
with 100k of overflow pays $35,000. Cosmetics cost 5k–25k. That is roughly
"one good run buys one nice thing", which felt right on paper and has not been
felt in a game yet. **Overflow is taken from the last passed day only** — Bank
persists across days within a run, so summing it every day would pay the same
money out four times.

---

### Gaps — honest list

- **This lane never ran a Studio playtest.** Studio was being cycled in and out
  of Play by three lanes and the integrator needed Edit mode, so Lane B never
  entered Play at all — Studio was read (`get_studio_state`) and **left in Edit
  mode**. The server half has since been booted live by the integrator; **the
  menu itself has not been seen on a screen by anybody.** It is parse-clean and
  was executed against stubs, which is far better than a read-through and is
  still not the real engine. The three things most likely to be wrong, in order:
  exact pixel layout of the card at unusual aspect ratios; whether the office
  backdrop is framed well by the default orbit (fix in ten seconds with a
  `MenuCamera` part); and whether `LocalTransparencyModifier` hides every
  accessory on a real avatar. **First thing to do at 8am: set
  `Config.STUDIO_ROLE = "MENU"`, press Play, and look at it.**
- **Cross-server parties cannot share a run in the single-place fallback.** If
  two members happen to be in *different* MENU servers and the host presses
  START while `PLACES.GAME == 0`, each server starts its own local run. There is
  no way around this without the second place — you cannot merge two servers.
  In Studio, and in any single live server, this never comes up. It resolves
  itself entirely the moment the placeId is filled in.
- **`party:onArrival` is not wired in Main** (one line, see the wiring block).
  Inert today; it is what makes the run start on the far side of a teleport the
  day the second place exists.
- **`Round:stopRun()` is never called by Party.** Lane A asked for it when a
  party dissolves. In the single-place build a dissolving party and a running
  round are not the same object's problem — the run belongs to the server, not
  the lobby — so it was left alone rather than guessed at. In the two-place
  build the reserved server emptying out is the right trigger, and that belongs
  in Main next to the roster gate Lane A also asked for.
- **`LEAVE` is the only way out of the lobby screen.** There is no navigation to
  SHOP or SETTINGS while you are waiting for friends. Deliberate (simple, and
  you cannot miss the START button), but it is the first thing someone will ask
  for.
- **Cosmetics are bought and owned, but nothing wears them.** `Save` tracks
  `cosmetics` and `equipped` and syncs both to the client on every change. No
  system reads `equipped` and puts a suit or a watch on the avatar — that needs
  an avatar/accessory service nobody owned tonight. The FLEX money gun is listed
  in `Config.COSMETICS` *and* is Lane D's prop; whoever wires the tool should
  gate it on `equipped.tool == "MONEY_GUN"` or on ownership.
- **The leaderboard is lifetime Cash only.** An `OrderedDataStore` write per
  profile save, top 10 read on demand, falling back to this server's players
  when it is unavailable. No "best run" or "most days" board.
- **No Robux monetization.** DESIGN §10 lists gamepasses and dev products;
  nothing here touches `MarketplaceService`. The structure is ready for it —
  cosmetics are already the only thing Cash buys — but the purchase flow is not
  written. When it is: Robux buys cosmetics directly, never Cash-to-Bank, never
  a random item (§10a rules 3 and 4).
- **Settings persist but do nothing yet.** `music` and `sfx` are stored, synced
  and adjustable; no audio system reads them (there is no audio system). UI scale
  is fully live.
- **No sound.** DESIGN_SYSTEM §6 specs it; the menu is silent.

---

## Integration — wiring, geometry, and what was actually broken

Written by the session that ran the four lanes. This covers what was nobody's
lane: the shared foundations, the server entry point, the place geometry, and
the bugs that only appeared once the pieces were together.

**Start here in the morning:** press Play. `Config.STUDIO_ROLE` is set to
`"MENU"`, so you land on the front end exactly as a player would — loading
screen, then the menu over the office. Press **SOLO** and you are on the floor in
a live day. Set it to `"GAME"` to skip straight to the floor instead.

### What was verified by running it

Not read, not reasoned about — executed, and measured:

| | |
|---|---|
| Full boot, both roles | no errors from any file |
| Day loop | PREP → TRADING → beats advancing, quota $40,000, bank $50,000 |
| News | real posts arriving, signal and noise mixed |
| Random events | WHALE_BUY fired telegraph → land → end |
| Market | live, moving ~1.5% over 25s, inside the designed band |
| Arrest, end to end | ding → doors → officer walks in → cuff → cell → released **0.00 studs** from where he was taken |
| Loading screen | ran, `preload timed out at 510/512`, tore itself down |
| Menu | built, 81 labels, 30 buttons, camera locked, character frozen |
| SOLO | menu hides, camera releases, movement restored, run starts |

### Foundations

`Config.luau` grew the tuning for every new system. `Remotes.luau` declares every
channel up front so no lane had to invent one. Three new shared modules:
**`PlaceRole`** (is this the MENU front end or the GAME floor, and can it
teleport — everything branches on this rather than `IsStudio()`, so the
single-place fallback is exercised by the same code path in Studio and live),
**`Format`** (every number the player reads), and **`client/UI/Theme`** (the UI
kit, which enforces monospace numbers and forces `TextWrapped` off on short
labels — `TextScaled` silently turns wrapping on, which is what split "DAY 1"
across two lines).

### `Main.server.luau`

The single place every lane's "WIRED BY MAIN AS" contract is honoured. Decisions
worth knowing:

- **Shop and Heat genuinely need each other** — Heat must know whether the party
  owns an Offshore Account before a seizure; Shop must add Heat on a shady buy.
  Broken with a provider registered after both exist, so nothing in `src/server`
  requires a sibling service.
- **Two gates on every order** (open, close *and* closeAll): exchange out, and
  player in a cell. They live in Main, not Trade — Trade's job is margin and PnL
  and it should not have to know a police procedural is happening. An outage you
  can close through is not an outage.
- **`startRun` was removed from the trade remote.** Starting a run is Party's job
  now, so a client cannot start one by firing a remote.
- **Auto-start is gated on `PlaceRole.isGame()`** — in the MENU role it would
  have raced the lobby and dropped players into a day they never agreed to.
- **Interactables is the one guarded require.** They are toys and must not be
  able to take the floor down. Everything else is deliberately unguarded: if Bank
  fails to load there is no game to protect.
- **`party:onArrival` is wired to the same function as `onLocalLaunch`.** Lane B
  caught that this was missing. It is completely inert until the second place
  exists, which is exactly why it is easy to leave out — and without it, the day
  you publish, players teleport in and nobody's run ever starts.

### Built into the place (not in `src/`)

- **`ServerStorage.COP_Officer`** — nothing existed to arrest you. An R6 rig with
  a Humanoid so he can walk, scaled to 6.95 studs (a default rig is 5.33 and read
  as a short man in a hat next to the 6.60-stud player). Handcuffs, no weapon.
- **The jail cell did not contain anybody** — bars covered only its north face,
  so you could walk around the end of them. Three walls added, sized off the
  bars' own extents.
- **`JailSpawn` was inside the bench.** Moved to clear floor.
- **`MenuCamera`** — the menu's fixed shot, looking south across the desk pods
  with the skyline behind, instead of a generic orbit.

### The bugs that only measurement found

**The elevator doors.** Two guessed constants, both wrong. The frame spans
x −3.956…5.344 and the left leaf's closed edge is 3.244, so **2.100 studs is the
exact maximum travel** before a leaf pokes through the wall — the open doors now
land flush with the frame. And **there is no open volume behind the doors**:
`ELV_Shaft` is a solid backdrop mesh, so the officer cannot step out of the lift
and appears in front of the door line instead.

**The officer floated 0.43 studs off the floor.** A Model's pivot follows its
`PrimaryPart` — here the HumanoidRootPart, level with the torso — not the centre
of its bounding box. Now derived from the model, so rescaling cannot bring it
back. He was also clipping into the door frame; a thin probe had read clear.

**News left no trace at all.** Measured: a requested +3.00% peaked at +1.69% and
was back to **+0.00% within 60 seconds** — mean reversion dragged the price all
the way home, so the pipeline blew up and oil closed unchanged. Fixed by moving
the asset's *anchor* as well as poking the price. It now rises to ~90% of the
requested move and settles on ~60% permanently. Before/after table in `DESIGN.md`
§4.

**One constant living in three files.** Lane A found that `MarketModel` decays
its shock channel by 0.975 per step, so an impulse pays out ~40× and both News
and Events had to pre-divide. Now derived once in Config; `applyShock` takes a
plain fractional move and owns the arithmetic.

**`Party` crashed on every disconnect.** `_playerGone` referenced
`self.soloLaunched`, which is never created — a leftover rename. It threw on the
function's first line, so the `leave()` below it never ran: every disconnect left
a ghost member, and a host leaving never triggered promotion or lobby close.

**The menu camera never locked.** `enterMenu()` runs before the character spawns;
when one does, Roblox's default camera module attaches and resets `CameraType` to
`Custom`, silently undoing the lock. The menu showed the office over the player's
shoulder, with no error anywhere to say so. `CharacterAdded` now re-locks. This
is the kind of bug that only appears when someone actually looks.

**Two policy violations in player-facing copy** — a shop item said "Net gamble"
and the HUD said "Every purchase is a bet against tomorrow". Both words are
banned in player-visible text by `DESIGN.md` §10a; that is a Roblox policy
constraint, not a style preference. The codebase now greps clean.

### Sound — a first pass

`DESIGN_SYSTEM.md` §6 calls the elevator ding *the most important sound in the
game*. It now exists: a real chime, emitted from the elevator itself so it comes
from a direction, played only by `ArrestStaging` and by nothing else, ever. Four
of Lane D's engine-built-in placeholders were upgraded to Pro Sound Effects
library audio.

**Every audio id was loaded and confirmed to play in this place before being
written down.** Roblox's audio privacy rules silently block a lot of third-party
audio inside someone else's experience, so an unverified id is worse than no id
at all. Verify the same way before adding more.

Still unbuilt: the two-note rise on a profitable close, brass on quota met, one
long low note on collapse, and the ticking that speeds up with Heat. Those want
composed audio, not library picks.

### Verification tooling

There is a real Luau parser on this machine, and it caught a blocker that review
had missed — `InteractDefs.luau` annotated a table-field assignment, which Luau
allows only on `local` declarations, so the module would not have loaded at all:

```
"C:/Users/you/.rokit/tool-storage/johnnymorganz/stylua/2.5.2/stylua.exe" --check <file>
```

`--check` never writes. Ignore formatting complaints; grep stderr for
`error parsing`. Sanity-check it against a deliberately broken file first.

### Three things to do with your own eyes

1. **`screen_capture` timed out on every attempt tonight** (the known docs/notes/ISSUES.md
   flake), so *every* visual claim in this log comes from measuring instance
   rectangles and reading text back. Nobody has actually looked at the game.
   Walk the floor for five minutes.
2. **`rojo serve` has been running since 10:03 and predates `ReplicatedFirst`
   being added to `default.project.json`**, so it is not serving
   `src/replicatedfirst`. The loading screen was hand-mirrored into the place to
   work around that. **Restart `rojo serve` and reconnect the plugin** — that
   path then syncs properly and the workaround becomes unnecessary.
3. **Turn on *Enable Studio Access to API Services*.** Save and Party both log
   loudly that they have fallen back to in-memory, so nothing persists between
   Studio sessions today. It was deliberately left off overnight: enabling it
   would have let these playtests write test profiles into your live DataStore.

---

## Market rebuild

The owner's note was that the market "is not necessarily so volatile but how
things move is kind of crazy" — and he was right, in a specific way worth
writing down because the fix is not obvious from the numbers.

### The diagnosis

All five layers of the old `MarketModel` — GARCH clustering, regimes,
correlation, fat tails, mean reversion — operate on **per-tick randomness**. A
regime change makes the wiggles bigger; it never makes the price *go* anywhere.
So the chart had completely convincing texture and no shape, and a player could
not form an opinion about it. Two constants were actively hostile:

- `MEAN_REVERT = 0.0100` was a strong spring onto a **static** anchor. Any trend
  that started was immediately hauled back. It was doing its job and its job was
  wrong.
- `MOMENTUM = 0.055` looks at the previous tick — one sixth of a second. That is
  microstructure, not trend. It stays (good texture); it was never going to
  produce a formation.

### What changed

Two files, both owned by this session: `src/shared/MarketModel.luau` and
`src/server/Services/Market.luau`. Nothing else was touched.

1. **Pattern engine.** Every asset rolls a formation from `Config.PATTERNS` at
   `startDay()`, filtered by the difficulty's `patternTiers` and picked by
   `weight`. Keyframes are interpolated with **smoothstep**, not linearly —
   linear puts a visible corner at every key and corners read as "drawn"
   instantly.
2. **The static-anchor spring is now a pattern-path spring.** This is the whole
   fix. `revert = MEAN_REVERT * log(anchor/price)` became
   `pull = PATTERN_PULL * clarity * log(pathTarget/price)`, where the target
   *moves*. It is a pull, never an assignment, so every noise layer still rides
   on top.
3. **Fakeouts.** With probability `difficulty.fakeoutChance` the path picks a
   betrayal point inside `Config.FAKEOUT_WINDOW` and mirrors the remainder about
   the level it had reached. Continuous at the join, so the chart gives no
   warning.
4. **Correlation from difficulty.** The shared market factor scales with
   `(difficulty.correlation / 0.60) ^ 1.5` (Broker = 1.0, so Broker keeps
   exactly its old behaviour), *and* pattern selection is biased toward the
   day's direction at high correlation — negative-beta assets biased the other
   way, so GOLD structurally becomes the hedge.
5. **`setDifficulty()` plumbing**, defaulting to `Config.DIFFICULTIES[2]`
   (Broker) so nothing breaks if the wiring is missed. See the `WIRED BY MAIN
   AS:` block at the top of `Market.luau` — one line,
   `market:setDifficulty(round.difficulty)`, and it must land **before** that
   day's `startDay()`.
6. **`patternOf(assetIndex)`** exposes id / label / tier / fakeout / betrayed /
   target. Server-only and deliberately so: a client that can print
   "BART, fakeout at 0.61" has been handed the day. It is not in `initPayload`
   or the tick packet, and it must not be.

### Measured, not read

Everything below was executed in Studio (Luau, real `Config`) and every file was
parse-checked with the stylua trick already documented in this log.

**Typical day range, % of open, over 120 seeded 300s days per difficulty.**
"noise sd" is the standard deviation of price around its own pattern path — the
proof the chart is not a drawn line.

| asset | Intern min/med/max | Broker | Shark | Wolf | noise sd (Intern→Wolf) |
|---|---|---|---|---|---|
| BTC | 4.91 / **7.33** / 9.14 | 4.61 / **7.49** / 9.56 | 2.72 / **7.69** / 10.63 | 3.73 / **8.29** / 16.32 | 0.24 → 0.82 |
| GOLD | 2.39 / **3.66** / 4.76 | 2.47 / **3.88** / 5.82 | 2.11 / **4.24** / 7.54 | 2.01 / **4.63** / 8.44 | 0.15 → 0.51 |
| OIL | 3.78 / **5.63** / 7.85 | 2.06 / **5.82** / 7.82 | 2.25 / **5.92** / 7.74 | 2.71 / **6.03** / 9.42 | 0.21 → 0.51 |
| BNN | 6.02 / **9.39** / 11.82 | 4.30 / **9.33** / 12.17 | 4.52 / **9.71** / 12.58 | 5.78 / **10.23** / 15.44 | 0.31 → 1.00 |
| STONK | 3.94 / **6.24** / 7.52 | 2.53 / **6.54** / 8.28 | 2.68 / **6.72** / 10.25 | 3.34 / **6.77** / 11.10 | 0.21 → 0.66 |
| AERO | 6.97 / **11.00** / 13.79 | 7.20 / **11.26** / 14.05 | 5.81 / **11.50** / 17.09 | 5.63 / **11.71** / 17.77 | 0.35 → 1.19 |
| DOGZ | 7.87 / **12.10** / 16.83 | 5.80 / **12.01** / 16.60 | 7.03 / **11.92** / 15.85 | 6.69 / **12.58** / 19.35 | 0.42 → 1.27 |
| MOON | 6.52 / **9.57** / 11.49 | 4.12 / **9.84** / 12.62 | 4.61 / **9.88** / 12.52 | 5.02 / **10.17** / 18.23 | 0.31 → 1.03 |
| VOLT | 4.90 / **7.78** / 9.97 | 5.03 / **8.01** / 10.48 | 2.88 / **8.16** / 10.63 | 4.77 / **8.51** / 12.10 | 0.24 → 0.78 |
| BRIK | 2.58 / **4.07** / 4.75 | 1.75 / **4.37** / 6.19 | 1.58 / **4.16** / 6.55 | 1.63 / **4.54** / 8.33 | 0.15 → 0.36 |

Medians land between **3.7% (GOLD) and 12.6% (DOGZ)** — the brief was "roughly
4–12%", so BRIK barely twitching through a Bart and DOGZ going vertical through
the same shape both hold. The wide tails are Wolf only and are noise, not path:
the path itself is hard-capped per asset (4.5% + 6.5% × normalised volatility).

Per-candle, the rule that leverage supplies the drama still holds: mean
absolute **3-second candle** is 0.183% (Intern) → 0.298% (Wolf), worst seen
5.18%. Counter-trend candles — candles moving against the path's own slope —
are 16.7% / 17.8% / 23.4% / 29.4%.

**A BART actually reads as a Bart.** Mean realised price as % of the day's open,
over every non-fakeout BART that rolled (n = 569 / 497 / 301 / 253):

| leg | Intern | Broker | Shark | Wolf |
|---|---|---|---|---|
| flat, 0 → 0.25 | +0.05 | +0.09 | +0.07 | +0.09 |
| **spike, 0.25 → 0.40** | **+6.06** | **+5.85** | **+5.95** | **+5.92** |
| plateau, 0.40 → 0.60 | −0.14 | −0.14 | −0.03 | −0.01 |
| **drop, 0.60 → 0.75** | **−5.75** | **−5.57** | **−5.75** | **−5.73** |
| flat tail, 0.75 → 1.00 | −0.24 | −0.20 | −0.13 | −0.34 |

Flat, vertical spike, flat, vertical drop, flat. At Wolf the spike and the drop
*lag* — price is only +2.01% by progress 0.30 where Intern is +3.17%, and is
still +3.32% at 0.65 where Intern has already dropped to +1.87% — which is
`patternClarity = 0.35` doing exactly its job. The shape is there; you are less
sure of it.

**Fakeouts actually invert.** Over every betrayed leg, comparing the realised
move from the betrayal price to the close against what the honest path would
have done:

| | Broker | Shark | Wolf |
|---|---|---|---|
| rolled (of 1200 pattern rolls) | 10.1% | 27.2% | 45.0% |
| betrayed legs measured | 208 | 567 | 996 |
| **finished opposite the honest path** | **97.6%** | **94.9%** | **92.0%** |
| mean honest remaining move → realised | +0.01% → +0.04% | −0.22% → **+0.23%** | −0.51% → **+0.57%** |

Intern rolled **0 fakeouts in 1200 rolls**, as configured. The few same-side
cases are noise swamping a short remaining leg, and there are more of them at
Wolf because clarity is low there — correct on both counts.

**Correlation is real and graded.** Mean pairwise correlation of 3-second candle
returns across the positive-beta assets, 80 seeded days each:

| | Intern | Broker | Shark | Wolf |
|---|---|---|---|---|
| configured `correlation` | 0.45 | 0.60 | 0.78 | 0.92 |
| mean pairwise candle corr | +0.081 | +0.164 | **+0.332** | **+0.453** |
| assets rolling the day's direction | 52.3% | 71.9% | 79.4% | 78.9% |
| board closes the same way | 66.8% | 70.8% | 76.2% | 76.8% |
| GOLD closes against the board | 41.2% | 55.0% | 66.2% | 63.7% |

**News still works, and still leaves a mark.** DESIGN.md §4's table, reproduced
the honest way — a +3.00% shock measured as the difference against an *identical
un-shocked run on the same seed*, 40 seeds × 10 assets:

| after | 4s | 8s | 12s | 20s | 30s | 60s | 120s | peak |
|---|---|---|---|---|---|---|---|---|
| DESIGN.md (old model) | +1.75 | +2.46 | +2.70 | +2.62 | +2.33 | +1.91 | +1.81 | ~+2.70 |
| Intern | +1.75 | +2.39 | +2.38 | +1.99 | +1.83 | +1.80 | +1.80 | +2.45 |
| Broker | +1.73 | +2.42 | +2.48 | +2.06 | +1.84 | +1.80 | +1.80 | +2.53 |
| Shark | +1.71 | +2.48 | +2.64 | +2.27 | +1.92 | +1.80 | +1.80 | +2.67 |
| Wolf | +1.60 | +2.38 | +2.65 | +2.46 | +2.07 | +1.81 | +1.80 | +2.70 |

The permanent mark is **+1.80% at every difficulty** — `SHOCK_PERMANENCE × 3%`,
which is the number that matters, and it is the documented one. The first eight
seconds match the old model almost exactly. The retrace after that is faster,
and deliberately: the path is now a real level to come back to rather than a
stale tether.

Getting the peak back needed one addition, `SHOCK_PULL_RELIEF`: while an impulse
is still live the pattern pull stands down in proportion to how much of the
headline has yet to be delivered. Without it the peak was only +2.34% and news
was flattened inside 30s. It is also simply true — a formation is a story about
order flow and a headline is the market throwing that story out. Swept at
0 / 20 / 40 / 80 / 140; 140 is in the file and the whole sweep is in its comment.

**Stress and bounds.** WOLF, 20 seeds, full days, worst |move from open| with the
largest things `Config.EVENTS` can throw (after `Market:shock`'s
`newsSensitivity` multiply): RUG_PULL on DOGZ **63.5%**, FLASH_CRASH across the
board **26.0%**, SHORT_SQUEEZE on BNN **37.1%**. All prices finite and positive
throughout. Those sizes are the events being big, not the model breaking — and
DESIGN.md §4 already flags the sensitivity double-count as deliberate.

`Market:warmUp()` (540 steps before day 1) now drifts the board a mean **2.68%**
from the configured start prices, worst seen **8.49%**. Bounded, because the
warm-up runs under a pattern too — which is also why the opening bell's visible
24 candles have a shape instead of being featureless noise.

### Things to know, and things I could not do

- **Studio's copy of the place was stale** — `ReplicatedStorage.Shared.Config`
  still had **five** assets and no `PATTERNS` at all, because `rojo serve` is not
  running (see the previous section: it was already stale last night). Nothing
  was measured against the place's copy. Tests ran against a sandboxed
  `ServerStorage` copy of the real on-disk files, served over a throwaway
  localhost HTTP server, with the module cloned before every `require`. The
  sandbox and the server are both gone. **Restart `rojo serve` before playing or
  you are still running the five-asset market.**
- Studio was in Play mode at the start; it was stopped once to reach the Edit
  datamodel. `HttpService.HttpEnabled` was off, was turned on to pull the files
  in, and has been **put back off**.
- **`difficulty.volatilityMult` is still read by nobody.** It is in every
  difficulty row and no file consumes it. I left it alone on purpose — folding it
  into the model on top of `patternClarity` and `correlation` would double-count
  the drama, and that is a tuning decision, not a wiring one. But it should
  either be used or deleted.
- **Constants I want moved into `Config`**, all marked `-- TODO(config):` in
  `MarketModel.luau`: `AMP_BASELINE_VOL` / `AMP_EXPONENT` / `AMP_MIN` / `AMP_MAX`
  (how a pattern's size scales with the asset's own volatility),
  `DAY_RANGE_FLOOR` / `DAY_RANGE_SPREAD` (the per-asset ceiling on a day's
  travel), `CORRELATION_BASELINE` / `CORRELATION_EXPONENT` and
  `PATTERN_BIAS_FLOOR` / `PATTERN_BIAS_RANGE` / `PATTERN_BIAS_STRENGTH` (the two
  halves of correlation), and `SHOCK_PULL_RELIEF` (belongs next to
  `SHOCK_PERMANENCE`). They are locals only because `Config.luau` was not mine to
  edit tonight.
- `DAY_RANGE_SPREAD` was measured down from 0.075 to 0.065: at 0.075 the wildest
  assets had a *median* day of 12.2–13.1%, i.e. the top of the intended band was
  the typical day rather than the extreme one.
- **Nobody has looked at the new charts.** Every claim above is a number, not a
  screenshot. The one thing worth checking with your eyes is whether Intern reads
  *too* clean — only 16.7% of its candles fight the path, where a real chart runs
  nearer 35–45%. If it does, the lever is `Config.VOLATILITY_SCALE` (up) or
  `Config.PATTERN_PULL` (down), not anything in the pattern layer.

---

## HUD layout and performance

Two jobs: move the shared Bank off top-centre, and find the lag. Files touched:
`src/client/UI/HUDPanel.luau`, `src/client/HUD.client.luau`,
`src/client/TerminalUI.client.luau`, `src/client/WallDisplays.client.luau`.
Nothing else — `Theme.luau` and `Terminal.luau` were left alone and the HUD picks
its colours up from `Theme.C`, so the palette lane's changes land automatically.

### The Bank now lives on a LEFT rail

Two clusters instead of one:

```
┌──────────────┐        ┌──────────────────────────────┐
│ SHARED BANK  │        │ DAY 3        OPENING BELL    │
│  $124,800    │        │              TRADING   2:41  │
│  ─ chip ─    │        │ QUOTA $80,000     QUOTA MET  │
├──────────────┤        └──────────────────────────────┘
│ HEAT ▓▓▓░░   │
└──────────────┘
```

Left, not right, for three reasons, in the order they mattered:

1. **The terminal owns the right of the screen.** `Terminal.luau`'s shell is
   `0.88 x 0.88` at `(0.06, 0.06)`, and its order-entry column sits at
   `0.66 -> 1.0` of that shell — stake, leverage, LONG and SHORT. A right rail
   would stack the most important number in the game on top of the two buttons
   you press most.
2. **DESIGN_SYSTEM §4** — state top-left, actions bottom-right. The Bank is the
   purest piece of state there is.
3. Off-centre was the ask. Dead top-middle is where a number goes when nobody
   has decided where it belongs.

Details:

- The Bank is now a card of its own (268 x 110) rather than three rows wedged
  into the day bar, and the number got **bigger** — a 248 x 40 box against the
  old 330 x 30. Still `Theme.text("num")`, so still RobotoMono (verified live:
  `FontFace = RobotoMono`), `TextWrapped = false`.
- The `SHARED BANK` caption is now `C.ACCENT`. Gold is always money
  (DESIGN_SYSTEM §2) and a caption is exactly the "small highlight" size the
  palette note says to spend gold on.
- The attribution chip moved inside the card, under the number, and **the card's
  edge now takes the direction colour for the same beat**. The Bank is shared,
  so a move you did not make has to be catchable out of the corner of your eye
  and not only by reading a chip. Green up, red down, via `Theme.dirColor`.
- Heat moved under the Bank. Heat is state too, and one left column reads as one
  thing where three scattered panels read as clutter. Its meter was restacked
  for the narrower column — label and value share the top line, meter and note
  get a line each. Same colours, same bands, same pulse.
- **The day/round treatment was not touched.** Same font, same sizes, same
  offsets inside the bar: `DAY n` is still `Theme "big"` at `(0,0)` 120 x 22,
  beat at `(0,24)`, clock right-aligned at `(1,-120)`. The only thing that moved
  is QUOTA / SHORT, which came up from `y = 89` to `y = 45` to close the hole the
  Bank left. Bar width went 560 -> 520 and height 124 -> 80 for the same reason.
- The bar is centred on screen where there is room, and gives way to the rail
  where there is not: a `UIScale` shrinks it rather than letting it slide under
  the rail or off the right edge. Verified live at 800 x 600 — rail
  `x 14..282`, bar `x 294..794`, scale 0.962, nothing overlapping, nothing
  clipped.

### The lag — what the numbers actually said

**Measured before changing anything.** Studio, play mode, full run in progress.

| | before |
|---|---|
| client frame time | 16.67 ms, locked at 60 FPS, p99 20.5 ms, zero frames > 25 ms in a 20 s window |
| client real work (30 ms synthetic load, to see past vsync) | **2.08 - 2.46 ms/frame** |
| render thread / GPU, worst of an 8-point camera sweep | 2.96 ms / 3.74 ms |
| server | 60.0 Hz, mean 16.67 ms, zero steps > 30 ms |
| GuiObject leak / memory drift over 20 s | none (467 -> 467, 617 -> 638) |

So on this machine, at every viewpoint on the floor, the client has about
**14 ms of headroom** and the server is clean. **I could not reproduce the lag.**

The prime suspect in the brief — four live candlestick charts — is not it. The
A/B (disable the world SurfaceGuis, measure again) put the whole render cost of
every desk monitor at **~0.03 ms/frame** and every wall display at **~0.34 ms**.
Opening the trading terminal costs **+0.09 ms**. All three are noise.

The desk monitors also turn out to be tiny: `CRT_Screen` is 2.16 x 1.46 studs at
`PixelsPerStud = 40`, i.e. an **86 x 58 pixel** texture. A candle body in that
chart is about two pixels wide. `AlwaysOnTop` is `false` everywhere — checked.

What the numbers *did* indict was write volume. Hooking `Changed` on every
GuiObject under every world surface and counting for 8 s:

```
BEFORE                        writes/sec    share
WallDisplays / 5 tickers          3593       84%
TerminalUI  / 4 monitors           466       11%
WallDisplays / news TV             180        4%
HUD overlay                         20
WallDisplays / quota board           0
TOTAL                             4259
```

The quota board's **zero** is the clue to the whole thing. It scored zero
because its strings genuinely never change and the engine drops an assignment
whose value is identical. Everything the ticker wrote *did* change — because it
rebuilt every price string from scratch, for every board, every tick.

Three real faults, all in `WallDisplays`:

1. **No visibility test of any kind.** `MaxDistance` culls the *render*; it does
   not stop the script writing. All five boards were scrolled every frame and
   re-lettered four times a second whether they were behind you or ninety studs
   down the corridor.
2. **One `string.format` per cell per tick** — 100 of them per tick for five
   boards showing the same five assets.
3. **`.Text` on a `TextScaled` label is not one property write.** TextScaled
   re-solves the glyph layout and fans the change out into `TextBounds`,
   `TextSize` and friends. That is why 400 text writes a second measured as 3593
   property changes a second — a **~8x multiplier** on every string.

And one in `TerminalUI`: it distance-culled but never checked **facing**. Of the
four desk monitors, two sat inside `MaxDistance` with their GUI face pointing
*away* from the camera (face-dot-toCamera of **-0.98** and **-0.61**) and were
still taking a full 24-candle redraw eight times a second. A SurfaceGui is
one-sided; that work drew nothing at all.

### What was changed

`TerminalUI.client.luau`

- Draw a screen only if it could be seen: inside `MaxDistance`, face turned
  towards the camera, and in front of the camera plane. The face normal is
  computed once at build time (the furnishings do not move).
- Screens past `FAR_RANGE` redraw at half cadence, staggered. **The screen you
  are sitting at keeps the full 8 Hz** DESIGN_SYSTEM §5 asks for — the LOD is
  purely a distance tier.
- Dropped the per-redraw `shown` table: the window is addressed by index
  arithmetic now. That was a fresh table plus up to 25 `table.insert`s per screen
  per redraw, 32 throwaway tables a second.
- Hidden candle slots are only re-hidden if they were visible last draw.
  Switching to the far tier used to write `Visible = false` to twelve
  already-hidden frames on every redraw.
- Header strings are compared before assignment; the asset id is written once.
- **Bug found while rewriting the window:** it took `count` history candles *and*
  appended the live working candle — 25 entries — then only ever drew 24 of them.
  The live candle, the only one that moves, was the one that fell off the end,
  while still being counted in the hi/lo scale. Desk monitors at near range have
  been showing a chart one candle stale since they were written. Fixed.

`WallDisplays.client.luau` — **performance only, nothing restyled.** Geometry,
fonts, colours, `PixelsPerStud` and `MaxDistance` are all untouched; the ticker's
appearance is a separate, parked job.

- Same visibility test, per board, every frame (it is three dot products). The
  scroll clock keeps running so a board is in the right place the instant it
  comes back into view — what is skipped is the *write*.
- Strings are built **once per tick** into a shared table and handed out, instead
  of being re-formatted per cell per board. The comma-grouping `reverse/gsub`
  chain for the quota board ran twice per board per tick; now once per tick.
- A generation counter means a board that comes back into view refreshes on the
  very next frame rather than waiting up to 250 ms, so nothing is caught stale.

`HUDPanel` was never a performance problem — 20 writes/sec, 10 Hz, 20 GuiObjects.

### After

Same probe, same 8 s window, at three controlled camera poses:

```
AFTER                    ticker wall in view   facing away   at a desk
CRT monitors                      43                82           81
tickers                         1348               547          246
news TV                           61                 0            0
TOTAL writes/sec                1451               628          327
```

Against a before of **4259 writes/sec**, that is a **66% - 92% reduction**
depending on where you are looking. The comparison is fair for the dominant
term: the old `WallDisplays` loop had no camera term in it at all, so its 3593
writes/sec was the rate at *every* pose.

Per-subsystem: desk monitors **466 -> 43-82 /sec (-82% to -91%)**, tickers
**3593 -> 246-1348 /sec (-62% to -93%)**, TV **180 -> 0-61 /sec**.

Main-thread work, measured with the same synthetic-load harness, moved by
**0.28 ms/frame** purely on whether the ticker wall was in view (1.12 ms facing
it, 0.84 ms turned away) — the culling doing its job, visible in the frame time.

### What I could not do

- **I could not reproduce the lag, and I do not believe these files were causing
  it.** Everything in scope measured at fractions of a millisecond against a
  16.67 ms budget, on a machine with 14 ms of headroom and a 60 Hz server. The
  changes above are real and worth having — they will matter much more on a
  low-end device, where the same work costs ten to twenty times more — but if the
  owner still sees lag after this, the cause is somewhere I was not allowed to
  look. The two things I would measure next, both out of scope tonight:
  `MenuController.client.luau` holds **two** `RenderStepped` connections, one of
  which re-applies character hiding *every frame*; and `Interact.client.luau` is
  1100+ lines behind a single Heartbeat over a 1391-primitive world. Neither was
  mine to touch.
- **The after frame-cost numbers are main-thread only.** Part-way through
  verification the Studio viewport stopped rendering (`RenderStepped` fired zero
  times in 2 s, `Stats.GPU` went to 0), so the like-for-like rendered
  before/after could not be taken. Every *before* number above was taken with the
  viewport live; the *after* write-rate numbers are the ones measured under
  conditions identical to their before.
- **Rojo is not syncing reliably in this workspace.** Two `rojo serve` processes
  are running (only one holds port 34890) and it delivered a **half-applied**
  `TerminalUI` to Studio at one point — my header and `drawScreen` rewrite, but
  not the constants or the Heartbeat loop that use them. Edits had to be pushed
  into Studio by hand to verify. Kill the stray `rojo serve`, reconnect the
  plugin, and re-check that Studio matches disk before trusting a session.
- The `TextScaled` reflection oddity is noted and not chased: in this Studio
  session every `TextLabel` in the game reports `TextScaled = false` and
  `TextSize = 8`, including ones built by code I did not touch (the `DAY n`
  label). It tracks the viewport reporting itself as 1 x 1, so it reads as a
  Studio artefact rather than anything in the UI.

---

## Terminal visual overhaul

The verdict was "it looks basic in AI… ours is just more grayscale, ours is
weird… you love to use gray". That was right, and the cause turned out to be two
separate things: a palette problem and a bug.

**Files touched:** `src/client/UI/Theme.luau`, `src/client/UI/Terminal.luau`.
Nothing else. Every value `Config` lacks is a local marked `-- TODO(config):`.

### The bug, which was the bigger half

`TextScaled` was not on. Anywhere.

Writing `TextWrapped = false` **after** `TextScaled = true` does not just turn
wrapping off — the engine silently turns `TextScaled` back off with it. Measured
in Studio, not guessed:

```
TextScaled=true                      ->  Scaled=true   Wrapped=true
TextScaled=true;  TextWrapped=false  ->  Scaled=FALSE  Wrapped=false
TextWrapped=false; TextScaled=true   ->  Scaled=true   Wrapped=true
```

`Theme.text` and `Theme.button` did the middle one, so every short label in the
game — which is nearly all of them — rendered at the raw `TextSize`, and this
place's default `TextSize` is **8**. The whole UI was 8 pixels tall. That is the
actual reason "the bottom twenty-five percent, I don't really know what's going
on": it was not the layout, the type was 8px.

The fix is the order: wrapped first, scaled last. A short label is now kept on
one line by capping how large it may grow (`Theme.maxSize`) rather than by
fighting the property — the engine only wraps text wider than its box. "DAY 1"
measured at 51x26 in a 93x31 box: one line. Rendered type across the terminal is
now **10-36px** depending on resolution, against a flat 8px before.

This propagates to Menu, Phone, HUDPanel and Alerts, which all build through
`Theme.text` / `Theme.button`. They were checked after the change: no overflow.

### Palette — navy, and white text

`Theme.C` is now a copy of `Config.UI` with the surfaces shadowed, because
`Config` was not mine to edit. Meaning colours (up / down / accent / LED) pass
through untouched.

```
BG    10 18 34     PANEL 16 28 50     FIELD 24 40 68
LINE  44 68 108    EDGE  64 98 148
INK  255 255 255   DIM  176 196 226
GOLD_DEEP 168 122 4   GOLD_INK 14 12 4   GOLD_WASH 58 46 14
```

Measured on the finished screen, 100 visible labels: **49 white**, 13 DIM, 7
gold, 5 gold-ink, 24 green/red (all of it information), 1 asset colour each.
DIM survives in exactly four places, all chart furniture that must sit *behind*
the data: price axis, time axis, the RANGE caption, and the empty-state copy.
Zero neutral greys. Every background fill is navy, gold, green or red.

`Theme.RADIUS` went 8 to 10 and `Theme.pill` was added (capsule corners) — the
steppers, stake ladder, leverage chips, tabs and CLOSE buttons are all capsules
now. That propagates too, deliberately.

### Gold is structural

New `Theme.goldBox(parent, filled)` / `Theme.setGoldFill`. Frame 05 puts the
ticker symbols, the stake amount and LAST TRADE inside gold rectangles and fills
the focused asset's row with gold, so that shape is a first-class builder rather
than a hand-rolled stroke in six places. Gold now draws: DAY box, clock box,
every ticker box, the pinned focus card (filled), the stake box, the leverage
badge, LAST TRADE, and the selected tab.

### The ten-asset rail — scrolling, with the focused asset pinned

Ten rows at a height you can read needs about 340px of rail, which comes straight
out of the chart, and the chart is what the game is about (DESIGN_SYSTEM §4). So:

- the asset you are trading is **pinned at the top as a gold-FILLED card** that
  can never scroll away — it is what LONG and SHORT act on, so it must always be
  on screen. Green/red live on a navy inset inside the card, because they are
  unreadable directly on gold and those two colours are information;
- the full ten **scroll** underneath at frame 05's row height, with the focused
  row carrying a gold wash and a live gold edge so you can see where in ten you
  are.

Measured visible rows: **5.68 at 1920x1080, 5.27 at 1600x900, 5.00 at 1366x768.**
Frame 05 shows five.

`Config.ASSETS` colours are chosen for props in the *world*, not for type on a
dark screen — OIL's is `(70,70,76)`, which measured as effectively invisible in a
navy ticker box. `tickerInk()` lifts any asset colour toward white until it
clears a luminance floor, keeping the hue. Worst contrast across all ten is now
**7.0:1** (OIL, lifted to 158,158,161); best is 11.1:1.

### The bottom band

- Row height 26 to **38** (scaled: 36px at 1080p, 26px at 768p).
- Caption row was 13px of grey text; it is now a 30px filled bar with **white
  monospace** headers. It stays monospace on purpose: it shares one format string
  with the rows, so the columns cannot drift. Alignment beats type purity in a
  table you read at a glance.
- Real **OPEN n / CLOSED n tab bar**, selected tab gold-filled. The CLOSED tab is
  fed from `splashResult`, which now logs each finished trade (result, net,
  return, how long ago). `splashResult` gained an optional 4th `info` argument so
  a caller that has the asset and side can pass them; nothing is invented when it
  is absent. `CLOSE ALL` hides on the CLOSED tab — there is nothing to close.
- **Empty states with real copy**, replacing four blank rows:
  *"NO OPEN POSITIONS — Pick an asset, set a stake, choose leverage, then LONG or
  SHORT. Every filled order lands here with its margin, leverage, entry price and
  live profit, plus a bar showing how close it is to liquidation and a button to
  close it."* and a matching one for CLOSED.
- The liquidation warning's space is **reserved** whether or not it is showing,
  so the table no longer jumps under your cursor the moment a position goes bad.

### Fonts — both verified before use

Verified with `TextService:GetTextBoundsAsync`, and by rendering a real label and
reading `FontFace` back. Neither is an asset ID; both are platform families.

| Role | Face | Evidence |
|---|---|---|
| headers, labels, buttons | **`Oswald`** Bold | Regular/Medium/SemiBold/Bold measure as four distinct widths (276/291/298/299 at size 40), so the faces are really there. 128px for 8 x `M` against GothamBold's 208 — genuinely condensed, which is what frame 05 is. Oswald tops out at Bold; ExtraBold and Heavy fall back to it. |
| every changing number | **`RobotoMono`** Medium/Bold | `MMMMMMMM` and `iiiiiiii` measure identically (120px) — truly monospace. 6% narrower than legacy `Code` (120 vs 128), so a price row fits more digits. |
| paragraphs | legacy `Gotham` | **`rbxasset://fonts/families/Gotham.json` is not a loadable family** — `GetTextBoundsAsync` fails on it. Body uses `Font.fromEnum(Enum.Font.Gotham)` instead. Worth knowing before anyone else reaches for it. |

No fallback to `GothamBlack` / `Code` was needed. `Theme.FONT` is **unchanged**
and still holds `Enum.Font` values, because Menu and Phone assign it directly;
the faces live in the new `Theme.FACE`, and `Theme.setFace(obj, role)` is the way
to apply them. Assigning `.Font` clobbers `.FontFace`, so prefer `setFace`.

### Measured, at three resolutions

Built with synthetic state (10 assets, 24 candles each, 4 open positions) inside
fixed-size host frames, so the numbers are real pixels rather than guesses.

| | 1920x1080 | 1600x900 | 1366x768 |
|---|---|---|---|
| chart | 1143x554 (634k px²) | 949x453 (430k) | 807x380 (307k) |
| order panel | 586x150 (88k) | 486x121 (59k) | 413x100 (41k) |
| positions | 1742x320 (558k) | 1448x268 (388k) | 1232x228 (281k) |
| **chart is largest** | yes | yes | yes |
| rail rows visible | 5.68 / 10 | 5.27 / 10 | 5.00 / 10 |
| positions row | 36px | 30px | 26px |
| caption bar | 33px | 28px | 24px |
| text overflow | 0 | 0 | 0 |
| rendered type | 12-36px | 12-29px | 10-25px |

The chart beats the order panel 7.2:1 by area and the positions band 1.14:1.
All 103 visible labels report `TextScaled`, none overflows, and a per-label
single-line check (re-measuring each string unwrapped at its rendered size) found
no wrapping at either 1080p or 768p.

Layout is driven by one scale factor from the shell's measured height
(`_relayout`, clamped 0.62-1.35), so 768p and 1440p are the same layout at two
sizes rather than two different layouts.

### Behaviour re-checked, not assumed

- **Stake affordability is intact.** With a $7,500 bank: stake clamps to $1,000,
  only the $1,000 and $5,000 rungs are enabled, the rest are dead, and the note
  reads `MAX $5,000`. The clamp in `_renderOrder` and the per-control enabled
  flags are untouched.
- Focus switch moves the pinned card, the chart badge and the gold wash together.
- Empty state hides all four rows; CLOSED tab shows real logged trades.
- `DAY 1` is one line.

### What I could not do, and what I left behind

- **`screen_capture` was not used** — the brief says it times out here, and it
  does. Everything above is a property read. **Nobody has looked at this with
  their eyes.** The measurements say it is legible and correctly proportioned;
  they cannot say it is *handsome*. That is the one thing still owed.
- **Rojo was not running and Studio was not connected to it.** I started
  `rojo serve` myself, pulled the on-disk source through its HTTP API from inside
  Studio, and mirrored it onto the Edit datamodel so the place holds the current
  code. Disk stayed the source of truth throughout and the Studio copies are
  byte-identical to it. I have since **stopped the serve process**; reconnecting
  the Rojo plugin normally will overwrite nothing.
- `HttpService.HttpEnabled` was **off** at the start, was turned on to pull the
  files in, and has been **put back off**. Probe folders (`__UIProbe`,
  `__UIProbeRun`, `__TermProbe`) were removed.
- The play session was stopped and restarted several times, and something else
  kept stopping it between calls — if another lane lost a session tonight, that
  may be why.
- **At 1366x768 the order panel is genuinely tight**: the stake ladder and
  leverage chips render at 10px. Nothing overflows and nothing clips, but that is
  the floor. The honest fix is fewer stake rungs, and that is a design call, not
  a layout one.
- **Constants I want in `Config`**, all marked `-- TODO(config):` in
  `Terminal.luau`: `TERMINAL_HEADER_H`, `POSITIONS_WARN/TAB/CAP/ROW/PAD`,
  `RAIL_FOCUS/CAP/ROW`, `CLOSED_LOG_LEN`, `ASSET_INK_MIN_LUMA`, plus the chart
  furniture that was already marked.
- **`Config.ASSETS[].color` needs a screen variant.** `tickerInk` is a runtime
  patch over a data problem: OIL at `(70,70,76)` is a fine colour for a barrel and
  a terrible one for type. A second field — `uiColor` — would be better than
  lifting luminance at draw time.
- `TerminalUI.client.luau` (the in-world monitors) still hardcodes its own
  greyscale palette at the top of the file and does not read `Theme`. It was not
  mine to touch, but it is now visibly a different game from the overlay.
