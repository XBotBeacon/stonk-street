# HANDOFF — CONTINUING STONK STREET

**Paste this whole file into a fresh chat.** It is written to be enough on its
own. You should not need to read the rest of the repo to start working, and you
should not try — `docs/notes/ISSUES.md` alone is 2,900 lines.

---

## 1. What this is

**STONK STREET** (internal name BrokeStreet) — a Roblox co-op
Wolf-of-Wall-Street trading game. Four players share ONE bank account and trade
leveraged assets in five-minute days against a rising quota. Miss the quota and
the firm collapses; survive to the last day and you cash out.

- Root: `C:\Users\you\OneDrive\Desktop\brokeStreet`
- Studio place: **"Broke Street"**, placeId `75778569375588`
- Owner: **Andrew**. PG-13 throughout, no exceptions.

**The single most important thing to understand about this project:**

> "This is Wolf of Wall Street after all. It isn't just like a funny Roblox game,
> it IS the funny Roblox game... the comedic aspect is the whole point people
> want to click on the game anyway. Because no one — I mean yeah, people want to
> trade. But that option's already out there in Roblox. We need the fun stuff."

The trading simulation is finished, calibrated and measured. **The comedy is the
product.** When you are choosing between two things to do, pick the funnier one.

---

## 2. Rules you cannot break

### Workflow
- **Code** lives in `src/` and reaches Studio through **Rojo live-sync**. Never
  hand-edit scripts in Studio; Rojo overwrites them.
- **Geometry and instances** go in through the **Studio MCP**
  (`mcp__Roblox_Studio__*`), in the **`Edit`** datamodel.
- **🔴 THE ROJO PLUGIN DROPS ITS CONNECTION EVERY TIME PLAY STARTS.**
  Measured independently by two lanes, 2026-09-28. `rojo serve` keeps answering
  on 34890 all session; the **plugin** disconnects when Play begins and does not
  come back on Stop, so everything edited after that sits on disk and never
  reaches the place. The playtest then runs the OLD module and behaves
  plausibly, which reads as "my change did not work" rather than "my change is
  not there". One session found **28 of 51 files stale**.
  **Working order: connect → edit → confirm the sync landed → playtest →
  RECONNECT → next edit.** Details and a byte-count check in
  `docs/notes/HANDOFF_SHOP_WARDROBE.md` §1.1.
- **🔴 A Studio playtest writes to the REAL DataStore.** Cash, cosmetics,
  codes, run history and both leaderboards persist into Andrew's account.
  `Save:devReset` and `Save:devDropRuns` (both Studio-only) put a profile back;
  know which one you need BEFORE a probe mutates anything.
- **⚠️ ALWAYS: stop play → verify the source in `Edit` → start play.**
  Starting a playtest right after writing a file silently boots the OLD code.
  This cost **six** rebuild cycles in one session and presented six different
  ways: a gate that did not gate, an asset list missing two entries, a rail with
  no divider, a rig that spawned nothing. One `Source:find` check catches it:
  ```lua
  return RS.Shared.Config.Source:find("MY_NEW_THING") ~= nil
  ```
- **Anything built with `datamodel_type: "Server"` during a playtest is
  DISCARDED when play stops.** Rigs, models, folders — all of it. Build in
  `Edit`.
- **Do not edit `src/shared/Config.luau` in place.** Append at the end, or use
  `table.insert` / direct key assignment on existing tables. Several lanes work
  in that file. There are many precedent blocks to copy at the bottom.
- Studio is shared with other chats. Say so before a long Studio stretch.
- **Log everything in `docs/notes/ISSUES.md` under a new dated heading.** Newest entries go
  at the TOP, above the previous newest.

### Verification
- **Measure, never look.** `screen_capture` times out essentially always —
  `RenderStepped` never fires when Studio is driven through the MCP, so there is
  no frame to capture. Read sizes, positions, raycasts and `TextBounds.Y` back
  out of the datamodel.
- **To read live CLIENT state**, inject a LocalScript into `PlayerGui` that
  writes its answer into a `StringValue` you then read. That injected script
  *can* `require()` the real module instance — the fresh-VM problem belongs to
  the MCP executor, not to the probe. Clean both up afterwards.
- **`BindableFunction` deep-copies tables across the boundary.** A table you get
  back is a snapshot, not a live reference. Sampling `model.state` through the
  debug hook reads frozen values forever. Poll through a method instead.
- Studio-only debug hook at `ServerStorage.BS_Debug`:
  ```lua
  local hook = game:GetService("ServerStorage").BS_Debug
  hook:Invoke("round", "startRun", { "Tester" }, "Broker")
  hook:Invoke("round", "_beginTrading")
  hook:Invoke("trade", "openPosition", "Tester", "BTC", 1, 10000, 25)
  hook:Invoke("round", "__get", "day")     -- read a field
  ```
  Exposed: `fortune, calls, trade, bank, round, market, heat, news, setPieces,
  events`. Add yours to the `svc` table in `Main.server.luau`.
- Accessors for live client singletons: `Phone.get()`, `Terminal.get()`.

### Owner's taste — she will notice
- **Navy + gold + WHITE text.** Grey body text reads to her as generic AI work.
  Grey the *label*, never the *value*.
- **Nothing under 14px** at a 1393x841 window. Measure `TextBounds.Y` live.
  **Six separate sub-14px bugs have been found in this project by measuring**,
  every one invisible to reading the code.
- Deadpan copy. The situation is the joke. Never "Wanna flip a desk, champ?"
- Reference stills in `reference/frames/` are the art target. Frame 05 is the
  trading GUI master. Ignore their caption overlays.

### Language gotchas that have each cost an hour
- **Luau rejects a statement beginning with `(` directly after a line ending in
  `)`** — ambiguous syntax. It takes the whole server down and the only
  client-visible symptom is `Infinite yield on ReplicatedStorage.Remotes`, which
  points nowhere near the cause. Assign to a local instead of writing
  `(x :: any):method()` at the start of a line.
- **A field and a method with the same name collide.** `self.interns` (array)
  shadowed `SetPieces:interns()` through the metatable and surfaced as
  `attempt to call a table value` pointing at the debug hook.
- **`TextWrapped = false` after `TextScaled = true` silently clears
  `TextScaled`.** Roblox treats the pair as coupled, and this place's default
  `TextSize` is **8**. The entire UI once rendered at 8px because of that one
  ordering. Set `TextWrapped` first.
- **`require()` caches by ModuleScript identity.** After editing a module,
  `:Clone()` it before requiring or the old version silently runs. This is also
  how to A/B a tuning change without touching disk.
- **`HumanoidDescription.HeightScale` does not apply in Edit mode.** Rigs come
  out at the default 5.18 studs. Use `Model:ScaleTo(target / 5.18)`.

---

## 3. Architecture in one page

**Server** (`src/server/`) — `Main.server.luau` constructs everything and wires
it. **Services never require each other**; they are joined by providers and
listeners registered in Main. That direction is load-bearing — the moment a
service requires one that depends on it, the graph has a cycle.

| service | owns |
|---|---|
| `Round` | the day loop and the ONLY authority on what phase it is |
| `Market` | prices, broadcast, candles; wraps `shared/MarketModel` |
| `Trade` | positions, leverage, liquidation, PnL |
| `Bank` | the one shared balance and who contributed what |
| `Heat` | the party-wide 0-100 meter and the arrest pipeline |
| `Events` | things that happen TO THE MARKET |
| `Fortune` | things that happen TO THE FIRM, plus the bull |
| `News` | things that get SAID (signal vs noise) |
| `DeskCalls` | the desk phone: a shady guy offers you a choice |
| `SetPieces` | events that walk into the room (NPCs, the TV broadcast) |
| `Interactables` | the toys: money gun, cigar, champagne, hoop, shredder |
| `ArrestStaging` | the lift doors, the officer, the cell |
| `Shop` / `Save` / `Party` | between-day spending, persistence, lobbies |

**Client** (`src/client/`) — `HUD.client` wires remotes to `UI/` modules.
`UI/Terminal` is the big trading screen, `UI/MarketStore` is the single
client-side market truth every surface reads, `UI/Phone` is the handheld,
`UI/Alerts` is banners and cards, `WallDisplays` is tickers/quota board/TV.

**Shared** (`src/shared/`) — `Config.luau` (~1,600 lines, the tuning surface),
`MarketModel.luau` (the simulation), `Remotes`, `Format`, `Headlines`,
`InteractDefs`, `PhoneCalls`.

---

## 4. What was built recently, and the numbers behind it

Everything here is measured. Do not re-derive it; do not casually undo it.

### The run has an ending
It did not until recently — the loop had no exit but failure. Difficulty now
sets a day cap (`Config.RUN.DAYS`: Intern 5, Broker 7, Shark 10, Wolf 14) and
passing the last day reaches **`CASHOUT`**, a second terminal phase parallel to
`COLLAPSE` in every mechanical respect. The only difference is a `survived` flag,
read in exactly one place each in `Save` and `Alerts`.

Quota is anchored to the starting bank so day one demands real profit:
`STARTING_BANK + 40_000 * day^1.55 * difficultyMult`.

### The market was retuned to its own design target
`Config.MARKET.VOL_GAIN = 0.25`. The market had **never been calibrated** —
`Config.VOLATILITY_SCALE` is read by nothing in the model (it is dead; there is a
note next to it) and no single constant controls the day range.

`MarketModel` takes a **similarity transform**: every log-price quantity scales
by one gain, every dimensionless gain/rate/ratio does not. Same trends, same
levels, same patterns, smaller.

| | before | after | target |
|---|---|---|---|
| day range | 17.2% | 3.9% | 3-6% |
| \|close−open\| | 4.98% | 1.51% | 1-2% |
| typical 8s move | ~9% | 0.28% | — |
| **3% headline vs noise** | **1.8x** | **7.3x** | — |

That last row is the one that mattered: a headline used to be smaller than the
noise it arrived in, so the whole signal-vs-noise pillar could not function.
**News and event magnitudes are deliberately NOT scaled by VOL_GAIN.** Raising
the gain makes the market louder relative to the news; that ratio is the thing
being tuned.

Downstream, leverage became playable without touching the ladder: x25 went from
liquidating 49% of the time inside 20 seconds to **2%**. x100 still liquidates
64% of the time **on purpose** — it is the lottery ticket.

### Margin tiers
`Config.MARGIN_TIERS`. Max leverage steps DOWN as position size steps up, exactly
as every real leveraged exchange works. The old rules accepted orders that were
**dead on arrival** — $50k at x100 opened at −204% of margin and liquidated on
the next tick, taking the whole stake with no warning. The rule lives in
`Config.maxLeverageForStake()` so the terminal greys out chips you cannot pick
*before* you commit.

### Events have severity and a day ramp
`Config.EVENT_TIERS` classifies **every** event 0-3; `Config.EVENT_RAMP` caps the
worst tier per day; `Config.EVENT_RAMP_SHIFT` makes harder difficulties escalate
sooner. **Day one is clamped to tier 0 on every difficulty.** Blessings are never
gated. `Fortune.new` warns at startup for anything unclassified.

Every packet is signed at the one place it leaves its service with `source` and
`tier` (`THE MARKET` / `THE FIRM` / `THE BULL`), and the banner renders both.
That was the fix for "an event fired and I do not know what caused it".

### The shady tickers
`BLDG` (somewhat shady) and `NRML` (super duper shady), below the honest ten
behind an `UNLISTED` divider. Selecting one repaints the **whole terminal**
green-black and nine insects crawl across the screen.

The spine is **Heat, not price**: holding one accrues Heat per second scaled by
how much of the firm is in the position. Sitting on it is the crime. Half the
firm in NRML gets you arrested in ~3 minutes.

Their shape is flat-flat-flat-VERTICAL, both directions, built from three new
per-asset knobs in `MarketModel` (`burstWeight`, `burstUp`, `burstRamp`,
`burstPermanence`). `burstPermanence` is the load-bearing one: by default a burst
does not move fair value, so every spike fully mean-reverts and there is nothing
to be right or wrong *about*.

Measured, $20k at x10 held 30s: NRML has the **best expected value on the board**
and the **widest spread in the game**, with ±37% tails.

### The interns
Knee-high NPCs (2.35 studs vs a 6.27-stud player) that swarm the floor and
leave. They do nothing at all and that is the point.

---

## 5. What to work on next

Roughly in the order I would take them.

### 🔴 The second place is not published
`Config.PLACES.GAME` is `0`, so everything runs single-place and the party
teleport path is completely inert. `docs/notes/PUBLISH_SECOND_PLACE.md` exists. On the
day it is published, the arrival path must work or players teleport in and no run
ever starts — `Main` already wires both entry points to one function specifically
to stop the two builds drifting. **This blocks shipping.**

### 🟠 Finish the shady tickers
Not built yet, from the same brief:
- **The list sparkline lies** — diverges slightly from the real chart. Never
  enough to be sure.
- **Gaps in the candle data** — a one-bar hole the honest assets never have.
  ⚠️ `TerminalUI` and `MarketStore` both assume a continuous series; design this
  WITH whoever owns the readouts, not at them.
- **`[SOURCE WITHHELD]`** on any headline naming a shady ticker.

### 🟠 The OHLC strip and position rows are width-limited
10 labels still render at 13px, not because of scale (that is fixed — see `pxT`
in `Terminal.luau`) but because the strings do not fit their columns. This is a
**column-design decision**: the OHLC strip runs six cells across a chart 0.66 of
the body, and a position row packs asset/side/margin/leverage/entry into one
sentence that wants to be columns. Ask Andrew which she prefers before
rebuilding.

### 🟠 The money gun is three rectangles
Her words: "it just has to get redone." The last Parts placeholder among the
toys. `Interactables:_buildTools`, the `MGN_MoneyGun` block. The path is proven —
`bodyFromModel` + the alias resolver took the champagne bottle from a Parts box
to a real mesh with no change to the grip. **The spray itself is already good**
(24 bills in flight, 11-stud fan, 8% edge-on) — do not regress it; the `Muzzle`
attachment is what it reads.

### 🟡 Trend phases may be too long
`PHASE_MIN`/`PHASE_MAX` = 45-110s on a 300s day. A 110s phase is a third of the
session at a constant slope — about 37 candles of straight diagonal, which is
what Andrew described as "y = x graphs". Halving both is the obvious first
try. **It is a feel call and wants a playtest, not a measurement.**

### 🟡 Difficulty separates on character, not size
Day range runs 4.1% (Intern) to 4.6% (Wolf) — a 12% spread. Arguably correct
(`DESIGN.md` §4 says difficulty should change the market's *character*), but
"Wolf should feel bigger as well as meaner" is a design call nobody has made.

### ⚪ Leaderboards tie at the cap
`Save` ranks best runs by days survived with bank as the tie-break. With finite
runs every winner ties at the cap and the board becomes a pure bank ranking.
Probably fine, possibly better, but nobody decided it.

### ⚪ Audio
Parked by Andrew explicitly. Four verified Pro Sound Effects ids went in for
the toys; everything else is engine built-ins. **Verify every id loads before
committing it** (`PreloadAsync`, check `IsLoaded` and `TimeLength`) — a dead id
is silent, and silence reads as "not implemented" rather than as a bug.

### 🟢 SHOPS / CATALOGUE / WARDROBE — has its own handoff
See `docs/notes/HANDOFF_SHOP_WARDROBE.md`. Built since this file was written: the
between-days **desk shop** (which had no client at all for a 75-second phase
that `Alerts` announces every day), a 30-item catalogue across 8 equip slots,
`Services/Wardrobe.luau` so cosmetics are actually visible, a codes feature,
and an inert Robux tier. Do not duplicate it; coordinate if you touch
`Config.COSMETICS`, `Config.SHOP_ITEMS`, `Shop`, `Save` or the menu shop.

Its open items worth knowing from outside the lane: six clean shop items are
**locked because they do nothing**, the four `stunt` cosmetics need `SetPieces`
scenes from the events lane, and bail still has no button.

### 🟢 EVENTS — being handled by a separate chat
See `docs/notes/HANDOFF_EVENTS.md`. Do not duplicate that work. If you touch
`Fortune`, `Events`, `SetPieces` or `Config.FORTUNE_EVENTS`, coordinate first.

---

## 6. Where to look things up

| you want | read |
|---|---|
| why something is the way it is | `docs/notes/ISSUES.md`, newest headings first |
| the design intent | `DESIGN.md` |
| colours, type, spacing, the 14px rule | `docs/DESIGN_SYSTEM.md` |
| the events lane | `docs/notes/HANDOFF_EVENTS.md` |
| publishing the second place | `docs/notes/PUBLISH_SECOND_PLACE.md` |
| the shop / catalogue / wardrobe lane | `docs/notes/HANDOFF_SHOP_WARDROBE.md` |
| the monetization case, and what is still Andrew's | `docs/notes/MONETIZATION_PROPOSAL.md` |
| the 38 shop icons, with image-gen prompts | `docs/notes/ICON_BRIEF.md` |
| tuning anything | `src/shared/Config.luau` — the comments carry the reasoning |

Every non-trivial decision in this codebase has its reasoning written next to it,
usually with the measurement that produced it. **Read the header of any file
before changing it.** Several of them document a bug that was fixed by the exact
change you might be about to undo.

---

## 7. The one thing to remember

Andrew can tell the difference between work that was done to finish fast and
work that was done to make the game good. She has said so directly. When you find
something suspicious, **measure it** — this project has a long history of bugs
that were invisible to reading and obvious to a probe: a dead volatility dial, a
market running 10x fast, positions that were dead on arrival, six separate
unreadable-text bugs, and an event gate that silently did nothing.

And when you are choosing what to build: **pick the funnier one.**
