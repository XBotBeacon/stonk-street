# STONK STREET — analytics and error reporting

Written 2026-10-05 (lane S3). Code: `src/server/Services/Analytics.luau` (server),
`src/client/UI/Telemetry.luau` + `src/client/ErrorReport.client.luau` (client),
settings in `Config.ANALYTICS` (end of `src/shared/ConfigLate.luau`), tests in
`src/server/Dev/Tests/Analytics.luau`.

Everything goes through Roblox **AnalyticsService**. Results show up on the
**Creator Dashboard → your experience → Analytics** about a day later. Nothing is
sent from Studio (Roblox drops Studio events anyway), so playtests never pollute
the numbers.

---

## Where to look on the Creator Dashboard

| Dashboard page | What it answers | Our events |
|---|---|---|
| **Analytics → Onboarding** (Funnels → Onboarding) | Where new players give up in their first session | The 15 onboarding steps below |
| **Analytics → Economy** | Where Cash comes from and goes, what sells | Cash / FirmBank / Robux economy events |
| **Analytics → Progression** | How far runs get, per difficulty, where they die | `Run <difficulty>` paths, levels = days |
| **Analytics → Custom events** | Liquidations, arrests, bail, which random events and stunts fire, errors | 9 custom event names |
| **Monetization** (built in) | Robux revenue | Roblox tracks this itself; our Robux economy events add the sku breakdown |
| **Retention / Engagement** (built in) | D1/D7 retention, session length | Nothing from us — Roblox computes it |

The full dashboard needs 10+ DAU and 10 play-hours for 7 days in a row. Data
older than 90 days rolls off.

---

## 1. Onboarding funnel (new players only)

Only players whose saved profile has **no finished run** (`stats.runs == 0`) send
these. Each step is sent once per player (Roblox also keeps only the first).

| # | Step name | Fires when | Side |
|---|---|---|---|
| 1 | Joined | the profile loaded (or 20 s passed) | server |
| 2 | Menu Shown | the menu's title screen came up | client → server |
| 3 | Tutorial Started | `Tutorial.run` began | client → server |
| 4–10 | Tutorial Step 1 … 7 | each "YOUR FIRST DAY · n / 7" card | client → server |
| 11 | Tutorial Finished | the tutorial ended; field = **Done** or **Skipped** | client → server |
| 12 | First Run Started | day 1's PREP of their first run | server |
| 13 | First Trade | their first position opened | server |
| 14 | First Trade Closed | their first position closed (any reason) | server |
| 15 | Day 1 Survived | day 1 passed (SHOP), or the run cashed out after ≥ 1 day | server |

**How to read it:** the biggest drop between two neighbouring steps is the
problem. A drop at 2→3 means the tutorial does not start; 3→11 with many
"Skipped" means the tutorial is too long; 11→12 means players do not find START;
14→15 means day 1 is too hard.

A player who skips the tutorial goes straight from 3 to 11 — steps 4–10 will
always be lower than 11. That is expected.

**If the tutorial changes length:** set `Config.ANALYTICS.TUTORIAL_STEPS` to the
new "n / N" count. Steps 11–15 move with it (they are `4 + N` … `8 + N`). Do it
before launch or accept a break in the chart on the day it changes.

---

## 2. Economy

Three resources (Roblox allows 10):

| Resource | Flow | transactionType | item SKU | Where it is logged |
|---|---|---|---|---|
| **Cash** (persistent) | Source | Gameplay | `RunPayout` (field: difficulty) | `Save:awardRun` |
| Cash | Source | Gameplay | `RedeemCode` (field: the code) | `Save:redeemCode` |
| Cash | Source | Gameplay | the `reason` string | `Save:addCash` (streaks, challenges, refunds — anything that uses it) |
| Cash | Sink | Shop | the cosmetic / stunt id (field: kind) | `Save:buyCosmetic` |
| **FirmBank** (the shared in-run bank) | Sink | Shop | the shop item id (fields: category, difficulty) | `Shop:purchase` |
| **Robux** | Sink | IAP | the sku (`PROD_SNACK`, `PASS_WARDROBE`, …; field: product/pass) | `Purchases` receipt grant and pass purchase |

**How to read it:** Economy → Sources vs Sinks shows whether Cash piles up (too
much payout, not enough to buy). The SKU table shows which cosmetics/stunts
actually sell. Roblox groups SKUs after the first 100 into "Other", and
transaction types after 20.

Robux has no "balance", so its ending balance is always 0. Real revenue lives on
the Monetization page; these events only add the per-sku split.

---

## 3. Progression

Path name `Run <difficulty id>` (one path per difficulty), level = the day,
level name `Day N`. Field 1 = **Solo** / **Group**.

| Status | When |
|---|---|
| Start | each day's PREP |
| Complete | a day passed (SHOP), and the final day on CASHOUT (field 2 = ending) |
| Fail | COLLAPSE on that day; field 2 = the ending: `COLLAPSE` or `FBI_BOAT` (the high-heat collapse) |

**How to read it:** Progression → pick a path: the day with the most Fails is
the difficulty wall. Compare the four paths to see whether a difficulty is
unfair. Runs a developer tool touched (dev-tainted) are never logged.

---

## 4. Custom events (fixed list — Roblox allows 100 names, ever)

| Name | Value | Field 1 | Field 2 | Field 3 | When |
|---|---|---|---|---|---|
| `Liquidation` | leverage | `x10` etc. | difficulty | day bucket | a position was liquidated |
| `Arrest` | 1 | difficulty | day bucket | cause | someone reached the jail beat |
| `Bail` | bail paid | difficulty | day bucket | | someone posted bail (logged on the payer) |
| `RandomEvent` | 1 | event kind (`SNEEZE`, `FIRE_DRILL`…) | `Tier n` | difficulty | EventDirector granted an event (logged on one player in the run) |
| `Stunt` | 1 | stunt id | difficulty | | a stunt fired (all lanes' stunts) |
| `PassOwnedAtJoin` | 1 (0 for None) | pass sku or `None` | | | a player joined owning passes (only once passes have ids) |
| `RunEnded` | days survived | ending | difficulty | Solo/Group | every run end, per player |
| `ServerError` | new occurrences | script | message (numbers → #) | place role | a server script error (see §5) |
| `ClientError` | new occurrences | script | message | place role | a client script error (see §5) |

Day buckets: `Day 1`, `Day 2-3`, `Day 4-6`, `Day 7+`. Fields are kept low-cardinality
on purpose: Roblox puts everything past 8,000 combined field values into "Other".

**How to read it:** Custom events → `RandomEvent` broken down by field 1 shows
how often each event really fires live; `Stunt` by field 1 is stunt popularity;
`Liquidation` by field 1 shows which leverage kills people.

---

## 5. Error reporting

- **Server:** `ScriptContext.Error` → deduplicated by signature (side + script +
  the message with numbers, addresses and player names taken out).
- **Client:** `ErrorReport.client.luau` listens to the client's
  `ScriptContext.Error`, sends at most 10 distinct errors a session (3 s apart) on
  the `ClientTelemetry` remote. The server re-checks: RemoteGuard's bucket, then
  5 a minute and 20 a session per player, strings clipped.
- Each signature is **sent** once, then again at most every 10 minutes with the
  count since; at most 6 error events a minute per server and 60 distinct
  signatures per server life.
- Everything is also kept in a **ring buffer** (last 50) on the server:
  **dev panel → INFO → ERROR LOG** shows the newest 12 with counts and who hit
  them. **INFO → ANALYTICS** shows the budget, what was sent, and the last events
  (in Studio: what *would* have been sent).

On the dashboard: Custom events → `ServerError` / `ClientError`, break down by
field 1 (script) and field 2 (message). A new row after an update is a regression.

---

## 6. Limits and safety

- Roblox: 120 + 20 × players requests per minute per server. We use
  `BUDGET_SHARE` (60%) of it; custom events and errors only `OPTIONAL_SHARE` (60%)
  of that, so onboarding/economy/progression are never starved. Anything over
  is dropped and counted (INFO → ANALYTICS "dropped").
- One player, one custom event name: `CUSTOM_PER_MIN` (6) a minute.
- Every hook in another service is one `pcall` line marked `-- S3`; the module
  pcalls every AnalyticsService call. Analytics failing cannot break gameplay.
- `Config.ANALYTICS.ENABLED = false` turns all of it off. `STUDIO_LOG = false`
  stops the `[Analytics:studio]` console lines in playtests.

## 7. Hook points (for whoever edits those files)

`Trade:openPosition` (first trade) · `Save:awardRun / addCash / redeemCode /
buyCosmetic` · `Shop:purchase` · `Stunts:_perform` (+ the StuntsFlex and
StuntsSpectacle overrides) · `EventDirector:request` · `Purchases:_process /
_onPassPurchaseFinished / _onPlayerAdded` · `Tutorial.run` (start, each card,
end) · `MenuController` enterMenu · Main's S3 block (Round phases, trade closes,
Heat arrest steps, ScriptContext, the remote, the INFO rows).
