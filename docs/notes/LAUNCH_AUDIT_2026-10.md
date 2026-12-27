# LAUNCH AUDIT — STONK STREET (2026-10-05)

A read-only pass over `src/` against what a public Roblox launch needs. It adds to
`docs/notes/OPEN_ITEMS.md` and does not repeat it. Owner items there (A1 Robux ids,
A10 icon/thumbnails, A12 publish, A13 live checks) stay where they are.

**Status of this document: FIRST PASS.** Presence and absence were checked by
grepping the whole of `src/` for each API. Four deep audits were started
(DataStore internals, every remote handler, retention/analytics, perf/platform/
compliance), but their results came in **after** this file was written. Rows
marked **(verify)** are based on presence only. Read the code before acting on them.

Legend: **OWNER** = needs her (Dashboard, uploads, decisions). **CODE** = can be
built now from `src/` without Studio. Effort S/M/L.

---

## What the grep shows (whole of `src/`)

| API / feature | Status | Evidence |
|---|---|---|
| BadgeService | **missing** | 0 hits |
| AnalyticsService (funnels, economy, progression) | **missing** | 0 hits |
| ScriptContext.Error / error reporting | **missing** | 0 hits |
| SocialService:PromptGameInvite (invite friends) | **missing** | 0 hits |
| ExperienceNotificationService | **missing** | 0 hits |
| PolicyService | **missing** | 0 hits |
| LocalizationService | **missing** | 0 hits (strings are hard-coded) |
| Daily login reward / streak | **missing** | the "streak" hits are the in-run streak board/EventDirector, not a login streak |
| Gamepad (`ButtonA` etc.) | **missing** | 0 hits |
| `TouchEnabled` | not used | input is handled through ContextActionService/ProximityPrompt/PreferredInput in 10 client files (Interact, Menu, TradingTerminal, Stunts, …). Whether that gives touch coverage needs checking per screen **(verify)** |
| DataStore session lock + BindToClose | present | `server/Services/Save.luau:25` (header: locking, retry/backoff, autosave, BindToClose), `:391`, `:635` (parallel flush inside ~30 s); `Party.luau:509` |
| DataStore request-budget checks | **missing** | no `GetRequestBudgetForRequestType` anywhere |
| Teleport failure handling | present | `Party.luau` TeleportInitFailed: 3 retries, then a local run (`docs/notes/PUBLISH_SECOND_PLACE.md`) |
| ProcessReceipt | present | `server/Services/Purchases.luau:478`; also wired through Save and `Main` **(verify idempotency: PurchaseId recorded and saved before PurchaseGranted)** |
| Text filtering | present where text is typed | `Passes.luau`, `Save.luau` FilterStringAsync (Floor Boss nameplate, OPEN_ITEMS A20) |
| Remote rate limiting | **thin** | 9 `OnServerEvent` handlers in `src/server`; only `Party.luau` has an explicit rate limit **(verify each)** |
| Tutorial skippable | present | `client/UI/Tutorial.luau:330` "SKIP TUTORIAL"; header `:6` says it includes a guided trade |
| Dev panel live | **ON in live servers** | `Config.DEV.LIVE = true` (`shared/Config.luau:2251`), users = one user id + group OWNER_GROUP_ID rank ≥ 254 |
| TestRunner in live servers | **loads in live** | `server/Main.server.luau:535-548` requires `Dev/TestRunner` with no `IsStudio()` gate (only the `BS_Debug` hook at `:509` is Studio-only) |
| StreamingEnabled | not set from code | only read in `DevPanel.luau:979`; it is a place setting |

---

## P0 — must fix before launch

| # | Item | Evidence | Who | Effort | How to finish |
|---|---|---|---|---|---|
| P0-1 | **Robux ids, game icon, thumbnails, place names, publish** | OPEN_ITEMS A1, A10, A12 | OWNER | M | As listed there. The store page also needs a **description** and **genre**. Neither is drafted anywhere in `docs/` (checked by grep). CODE side: draft the description now (see P1-9). |
| P0-2 | **Content maturity questionnaire** | Content on record: the arrest/cuffs (`SetPiecesMemes`), crude humour (CASUAL FRIDAY poop-stained undies, OPEN_ITEMS E), alcohol (champagne/ice bucket, `Wardrobe`), leveraged trading | OWNER | S | Fill in the Dashboard questionnaire honestly. Crude humour and alcohol references will likely put it at **Mild/Moderate**. Expect a 9+ or 13+ label, and pick the target audience with that in mind. Trading with **in-game currency only** is not real-money gambling. Keep every Robux product a fixed item (no random rewards). If a random Robux item is ever added, it needs PolicyService `ArePaidRandomItemsRestricted` and published odds. |
| P0-3 | **Live-server checks** (matchmaking round trip, dev-panel auth from an alt, a real receipt) | OPEN_ITEMS A13 | OWNER | S | Run them on the first private publish, **before** opening the game to the public. |
| P0-4 | **Dev tooling in live servers** — *S1 2026-10-05: FIXED in code (Services/DevGate: destructive actions, previews, grants and RUN TESTS only in Studio or a private server with developers only; INFO / .state / .report / MATCHMAKING SELF-TEST stay live; TestRunner re-checks; DevPanel header rule 8). Syntax-checked; Studio tests not run* | `Config.DEV.LIVE = true`; TestRunner loaded unconditionally `Main.server.luau:535` | CODE (+ owner decision) | S | Either set `LIVE = false` for launch, or keep the panel and gate the **test runner and destructive actions** on `RunService:IsStudio()` or `#Players:GetPlayers() <= 1`. A dev running a suite in a public server would move strangers' bodies and money. Check that every DevPanel request re-checks `Config.DEV` on the server (DevPanel.luau header says it does; **verify**). |
| P0-5 | **Remote validation pass** — *S1 2026-10-05: DONE in code. 12 handlers (not 9: the audit missed the 3 RemoteFunctions + DevRequest) read line by line (table below) and all behind Services/RemoteGuard; HIGH bug fixed (a NaN margin wiped the shared Bank). Suite Dev/Tests/RemoteFuzz written; Studio tests not run* | 9 server `OnServerEvent` handlers, rate limit only in Party | CODE | M | Add a shared `RemoteGuard` (per-player token bucket plus type/NaN/range checks: `typeof`, `x == x`, `math.abs(x) < 1e9`, string length caps). Wrap every handler with it. Above all: trade size/leverage/asset, shop buy, phone-choice index, prank target (must be in the same server/run and in range), bail. Then add a test that fires each remote with junk (NaN, -1, huge strings, wrong types) and asserts no state change. |
| P0-6 | **Receipt idempotency** — *S1 2026-10-05: VERIFIED (all four hold) + two holes closed: no grant into a profile that can never be saved (`Save:canCommit`), and the effect runs once per PurchaseId even when the record/write fails after it (`applied`). 3 Purchases tests added; Studio tests not run* | `Purchases.luau:478` **(verify)** | CODE | S | Confirm all four: the PurchaseId is stored in the profile; the grant is saved before `PurchaseGranted` is returned; `NotProcessedYet` is returned when the player is absent or the save fails; a duplicate PurchaseId is a no-op. If any is missing, fix it and extend `Dev/Tests/Purchases.luau`. |

## P1 — should do, first week

| # | Item | Evidence | Who | Effort | How to finish |
|---|---|---|---|---|---|
| P1-1 | **Analytics** | AnalyticsService: 0 hits | CODE | M | `LogOnboardingFunnelStepEvent` for tutorial steps 1..N (Tutorial.luau), menu → START → first trade → day 1 end → run end; `LogEconomyEvent` for Cash source/sink (payout, shop, Robux grants); `LogProgressionEvent` per day reached; `LogCustomEvent` for liquidation, arrest, ending id. Put all of it in one `server/Services/Telemetry.luau` called from existing hooks. Without this the owner cannot see where players drop. |
| P1-2 | **Error reporting** | ScriptContext: 0 hits | CODE | S | Server: `ScriptContext.Error` → count by message → `AnalyticsService:LogCustomEvent("error", …)` (deduped, capped per minute). Client: a small remote (rate-limited) that reports the first N distinct client errors. |
| P1-3 | **Badges** — *S2 2026-10-05: BUILT (13 badges, ids 0; owner list in docs/notes/BADGES_SETUP.md), syntax-checked, Studio tests not run* | BadgeService: 0 hits | CODE + OWNER (create badges, 0 R$ each after the free quota) | S | `Config.BADGES` with id = 0 (the same pattern as ROBUX), awarded through a pcall'd `AwardBadge` with a `UserHasBadgeAsync` cache. First ones: Welcome, First trade, First liquidation, Arrested, Survived day 7, each ending. These cost nothing to build and count as retention signals. |
| P1-4 | **Invite friends** — *S2 2026-10-05: BUILT (INVITE on the lobby code panel, LaunchData "party:CODE"), Studio tests not run; live-only* | PromptGameInvite: 0 hits | CODE | S | A button on the menu's party/private-code screen: `SocialService:CanSendGameInviteAsync` then `PromptGameInvite`. Pre-fill the private code via `ExperienceInviteOptions.LaunchData` and read it on join (`Player:GetJoinData()`) so the invitee lands in the lobby. |
| P1-5 | **A reason to come back tomorrow** — *S2 2026-10-05: BUILT (UTC login streak + 3 daily challenges, TODAY card), Studio tests not run* | no daily login / quest system found | CODE | M | A daily login streak (day 1..7 Cash ladder, saved `lastLoginDay` UTC plus `streak` in Save). Also 3 daily challenges drawn from events that already exist ("survive an SEC raid", "close 5 trades green", "rub the bull"). Show both on the menu. Needs a data-version bump plus default-fill (see P1-7). |
| P1-6 | **DataStore budget** — *S1 2026-10-05: DONE (budget-aware waits before every profile UpdateAsync, leaderboard writes skipped when low, autosave jittered and spaced, profile edits coalesced 3 s, leaderboard reads cached 60 s). See "S1 — Save internals" below* | no `GetRequestBudgetForRequestType` | CODE | S | Before autosave and leaderboard writes, check the budget and defer when it is low. Spread autosaves with jitter. **(verify** the Save.luau internals: load-failure kick or "don't save defaults" guard, schema version field.**)** |
| P1-7 | **Data versioning / backups** — *S1 2026-10-05: DONE (MIGRATIONS chain on `version`; unknown fields and newer versions preserved; daily backup of the profile-as-read in a NEW store `BrokeStreetProfileBackups_v1`, newest 3 kept; `Save:backupsOf(userId)` to read). Studio tests not run* | Save.luau **(verify)** | CODE | S | Make sure the profile has `version` and a migrate chain. Keep the last good profile under a `_backup` key once a day per player, so a bad build can be rolled back. |
| P1-8 | **Mobile pass on every screen** | no TouchEnabled; input is ContextAction/ProximityPrompt in 10 files; the terminal was measured at phone width (OPEN_ITEMS D9) | CODE (measure in the Client later) | M | List every keyboard bind (F2 dev, chair drive, emotes, menu keys). Each one needs an on-screen button (`ContextActionService:BindAction(..., true)` gives one) or a ProximityPrompt. Check that Menu, Phone, DeskShop, ShopKit, HUDPanel and Alerts work at 375x812 the way the terminal does. |
| P1-9 | **Store page copy** | not drafted | CODE (draft) + OWNER (paste) | S | Write a description of 3 short paragraphs (hook: one bank account, four traders; the cop in the lift; co-op leverage), the genre (Simulation / or Comedy), and social links (group link only, which Roblox allows). Use thumbnail concepts 1 and 3 from NAMING_AND_THUMBNAILS. |
| P1-10 | **Group rewards / follow** — *S2 2026-10-05: BUILT (The Company Lanyard, JOIN THE GROUP shop card), Studio tests not run* | GroupService: none for players | CODE | S | Optional joining the group (OWNER_GROUP_ID) gives a cosmetic, checked via `IsInGroup` (pcall). This also feeds the group's follower count. |

| P1-11 | **Tutorial never teaches liquidation** | It is shown once, via `settings.tutorial` (`Save.luau:102-105`, `MenuController.client.luau:634-642`). It is skippable (`Tutorial.luau:330, 381, 503-508`). It requires a LONG (`:534`) and a CLOSE (`:550`). The fake trade is calmed so it cannot lose, and the word "liquidation" never appears in the file. | CODE | S | Add one beat: point at the order preview's liquidation price, then show a scripted wick on a second, small x10 trade. Also change the "press" copy to "tap" when the PreferredInput is Touch. |
| P1-12 | **Progression / weekly reset** — *S2 2026-10-05: BUILT (career rank Intern → Partner; WEEK · SOLO / WEEK · GROUP boards), Studio tests not run* | Cash plus lifetime stats only (`Save.luau:160-172`). All 4 difficulties are open from the start. The boards are all-time `_v1`. | CODE | M | A career rank (Intern → Analyst → VP → Partner) from lifetime stats, shown on the nameplate. Add a weekly Solo/Group board (key suffix = ISO week) next to the all-time boards. |

Retention detail (follow-up agent pass): party/private codes and the Solo/Group/Lifetime boards are solid (`Party.luau:9-46`, `Save.luau:68-74, 1357-1403`). These are missing: daily rewards, quests, badges, PromptGameInvite, IsFriendsWith bonus, group reward, ExperienceNotificationService, AnalyticsService, ScriptContext.Error. Redeem codes exist (`Save.luau:1093-1118`).

## P2 — nice to have

| # | Item | Evidence | Who | Effort | How to finish |
|---|---|---|---|---|---|
| P2-1 | Gamepad / console | ButtonA: 0 hits | CODE | L | `GuiService.SelectedObject` navigation on Menu and the terminal; bind trade actions to the face buttons. Skip console in the launch settings until then. |
| P2-2 | Localization | no LocalizationService; strings hard-coded across Config/PhoneCalls/News | CODE | L | Turn on automatic text capture for the UI. The jokes are English-specific. Leave them English, and translate only the menu and terminal labels later. |
| P2-3 | Experience notifications | 0 hits | CODE + OWNER (Dashboard templates) | S | "Your desk is waiting / daily streak about to break" via ExperienceNotificationService. Do it after P1-5 exists. |
| P2-4 | Accessibility | P&L uses green/red | CODE | S | Add +/− signs and ▲▼ next to every P&L value (some may already exist; **verify**), plus a text-size option on the settings sliders screen. |
| P2-5 | Performance budget | 103k lines; many procedural set pieces; ShopKit placeholders = 44% of shop instances (ICON_BRIEF) | CODE | M | Log instance count and Heartbeat connection count per server every 60 s (dev panel). Destroy set-piece models at scene end. Real icons (A10) cut ~560 GUI instances. **(The per-loop audit was not finished in this pass.)** |

---

## Not covered yet in this pass (do next)

- ~~A line-by-line read of each of the 9 remote handlers~~ — S1 2026-10-05: done, see "S1 — every remote handler" below (12 handlers).
- ~~Save.luau internals: what happens when a load fails, lock steal timing, leaderboard write frequency~~ — S1 2026-10-05: done, see "S1 — Save internals" below.
- Every Heartbeat/RenderStepped loop and its PlayerRemoving cleanup.
- A copy review of PhoneCalls/News/Events for PG-13 wording.

---

## S1 — every remote handler (2026-10-05)

Every client->server remote, read line by line. All of them now pass
`Services/RemoteGuard` (a per-player, per-remote token bucket; `RemoteGuard.LIMITS`)
and are registered in `RemoteGuard.handlers` exactly as connected, so
`Dev/Tests/RemoteFuzz` calls the real handler with junk. "Before" is what the
read found; "Now" is what it does.

| Remote (kind) | Where | Before | Now |
|---|---|---|---|
| TradeRequest (event) | `Main.server.luau` | **HIGH: `margin = 0/0` passed every `<= 0` guard (NaN compares false), the margin tier returned rung 1, `Bank:debit(NaN)` passed, the Bank became NaN and the run collapsed for everyone; NaN then reached Save history.** No rate limit; `closeAll` / `bail` pushed full state to everyone on every call. `close` checked ownership (good). | 8/s bucket; action ≤16 chars; asset ≤24-char string, side whole −1..1, margin finite 1..1e9, leverage finite 1..1000, all floored; close id whole 1..1e9 and still `openedBy == who`; closeAll pushes only if something closed; a refused bail refreshes only the asker. `Trade:openPosition` rejects non-finite margin; `Bank:credit/debit/seize` refuse non-finite amounts. |
| ShopPurchase (function) / ShopRequest (event) | `Main` → `Shop:handlePurchase` | Item id capped at 40; params only read as `asset` (looked up) and `side` (must be ±1); no rate limit. | `RemoteGuard.wrapInvoke` / `wrap` (4/s), pcall'd; error text never returned. |
| ChairSpin (event) | `ChairService.server.luau` | NaN dropped, but ±inf was clamped into a full-speed spin; seat occupancy checked (good); no rate limit. | 40/s bucket; non-finite dropped. |
| PhoneCallReply (event) | `DeskCalls.luau` | Card id + act checked against the caller's own open card (good); `tostring(act)` of any size. | 3/s; id whole, act ≤24-char string, then the same own-card check. |
| InteractRequest (event) | `Interactables.luau` | Own token budget (25, 12/s) and kind whitelist (good). Slot `tonumber` with no range (NaN / huge). **Basketball aim: `math.huge` made a NaN direction that passed the clamp → NaN ball.** `_owns` failed OPEN (granted on error / unwired). | RemoteGuard 15/s in front; slot whole 1..256; act ≤16; aim must have finite components and magnitude < 1e3, result NaN-checked; `_owns` fails CLOSED for paid items (Cash cost > 0 or a pass item), free toys stay open. |
| MechanicsEvent (event) | `Mechanics.luau` | 0.25 s per-player gap except chant beats (unthrottled); tokens/beat/emote ids validated by each method (good). | 15/s bucket for everything incl. beats. |
| StuntRequest (event) | `Stunts.luau` | 0.5 s gap on fire; the stunt is the server's equipped one (never the client's); PA line range-checked (good). Not pcall'd. | 4/s; `line` must be a whole number 1..64 or absent; pcall'd. |
| PartyRequest (event) | `Party.luau` | 0.2 s gap; action ≤40; profile.* forwarded to Save, each handler typed (good). **joinByCode / create / ready … at 5/s = MemoryStore budget burn and code brute force.** | 6/s bucket; lobby state changes ≥1 s apart; join-by-code shares one budget (5, then one per 6 s) with PartyQuery. |
| PartyQuery (function) | `Party.luau` | 0.6 s gap, separate from PartyRequest; leaderboard read uncached per call. | + RemoteGuard 2/s, shared join budget, leaderboard cached 60 s per board in Save. |
| PurchaseQuery (function) | `Purchases.luau` | pcall'd; actions whitelisted; snack id must be in Config. No rate limit. | 3/s bucket. |
| DevRequest (function) | `DevPanel.luau` | Authorised per request, typed arg schemas, own rate limit (good). **Internal error text returned to anybody, including non-devs.** **Destructive actions and RUN TESTS allowed in any live server (P0-4).** | RemoteGuard 20/s; error text only to an authorised dev; DevGate (P0-4); BANK/HEAT/MARKET actions `requiresTaint`. |
| (S->C only) | everything else in `Remotes.luau`, plus Bodies/Spectacle/Stunts' own events | no server listener | — |

Also fixed in passing: `Party:_arrival` trusted the client TeleportData roster's
`display` (unfiltered) — now rebuilt from the real Player (`Names.of`), or the
username. `Save:setSetting` accepted ±inf (clamped to a real value) — now refused.

## S1 — Save internals (2026-10-05)

The DataStore deep audit's findings, in its priority order, and what was done
(`Services/Save.luau`, every edit labelled `-- S1 (2026-10-05)`; keys and the
stored shape unchanged — additive only):

1. **Lock force-stolen after ~4.8 s even when fresh → rollback on a quick rejoin
   or a teleport** (the old server's final write was refused as "session moved").
   FIXED: a fresh lock is never taken live; the join waits up to 25 s
   (`LOCK_WAIT_CAP`) for the other server's release, then is refused with
   "Your last session is still being saved. Rejoin in a minute. Nothing is
   lost." A stale lock (> `LOCK_STALE` 300 s) is still taken; **Studio keeps the
   old force** so a crashed playtest cannot lock the owner out. The autosave
   now writes **every** resident profile (it refreshes `lock.at`), not only
   dirty ones. A player who leaves while their load is in flight has their
   lock released.
2. **Party teleported even when `save:handoff()` failed.** FIXED: `handoff` now
   answers "safe to teleport"; Party tries it 3 times and only teleports the
   players it succeeded for. MENU: a stuck player runs the day locally (the
   profile is still owned and saved there). GAME: the return is retried every
   10 s, three times, then the honest kick.
3. **Three failures in a row (any player, even throttling) set `live = false`
   for the server's life and silently stopped every save.** FIXED: failures are
   counted and retried; only an API-access refusal (403 /
   StudioAccessToApisNotAllowed) goes in-memory. Every profile UpdateAsync waits
   (≤10 s) for `GetRequestBudgetForRequestType`; profile edits
   (buy/grant/redeem/loadout/plate/dev) are coalesced into one write per 3 s
   (`_saveSoon`); each write re-reads the live profile at request time, so a late
   retry can never put older values back.
4. **`awardRunToAll` paid everyone in the server and set partySize = #Players**
   (a fallback run in a MENU server paid menu players who were not in it).
   FIXED: Main passes `roster = round.roster`; only roster players present are
   paid; party size = roster size. No roster (Studio auto-start) = everyone, as
   before.
5. **A failed load left a blank `__noSave` profile with no notice.** FIXED:
   `view.saveNotice` ("Your save could not be loaded. Nothing from this session
   will be saved. Rejoin to try again."), shown as the menu's error line on
   hello and in the settings footnote. Still never written over the real one.
6. **sanitise dropped cosmetic ids no longer in Config and the next write made
   the loss permanent.** FIXED: unknown ids stay in the record; the view lists
   known ids only. Also: unknown top-level fields (a newer build's) are carried
   in `__extra` and written back; a newer `version` is never stamped down.
7. **Leaderboard GetSortedAsync uncached, reachable every 0.6 s per player.**
   FIXED: cached 60 s per board per server; leaderboard writes skipped when the
   SetIncrementSortedAsync budget is low (they are re-pushed on leave).
8. **Dev products applied their effect before the commit** (a failed commit + a
   redelivery to a fresh session could double-apply). FIXED in Purchases: no
   grant at all into a profile that cannot be committed; the effect is
   remembered per PurchaseId (`applied`) so a re-delivery in this server goes
   straight to record + commit. (A re-delivery to a DIFFERENT server after a
   failed commit still re-runs the consumable effect: that is correct, the first
   was never granted.)
9. **No soft shutdown.** ADDED: Party's BindToClose in a GAME server mid-run
   sends everyone back to the MENU (`LaunchRun { mode = "return", reason =
   "shutdown" }`), handing profiles off first; waits ≤ 20 s of the ~30 s
   BindToClose allows (Save's flush runs alongside).
10. **MemoryStore lobby registry went local-only forever after one failure.**
    FIXED: 30 s in memory, then MemoryStore is tried again (`Registry:_up`).

Also verified and kept: UpdateAsync everywhere for the profile; BindToClose
parallel flush with a 25 s deadline; receipts saved before PurchaseGranted.
Added: schema `MIGRATIONS` chain; a rolling daily backup (new store
`BrokeStreetProfileBackups_v1`, key `p_<userId>`, `{ v, days = { [UTC date] =
profile-as-read } }`, newest 3); finite-only numbers into stats, history and the
run award (the NaN Bank could reach history and boards).

**Tests (written, NOT run — Studio was in use):** `Dev/Tests/SaveSafety.luau`
(15 cases over fake stores, a fake clock and a fake Party), `Dev/Tests/RemoteFuzz.luau`
(11 cases), 3 new cases in `Dev/Tests/Purchases.luau`, and
`tools/remoteguard_check.luau` (lune; **run, passes**).
