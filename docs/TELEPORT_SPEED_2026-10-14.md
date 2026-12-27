# TELEPORT SPEED — 2026-10-14

The owner, playing live: "SOOOO long to teleport into game from the lobby with players". Solo felt faster.

This was a code-only pass. Nobody opened Studio, nothing was published, and the suites below have not been run yet. Nothing changes live until both places are published.

## The short answer

With a party, **the host was held back a fixed 6 s** (`LAUNCH_GRACE`) and sent on her own, after the members. Solo has no grace, which is why solo felt faster. The host is usually the one who pressed START, so she sat through all of it. Her members had already landed, and the run had already started PREP without her.

On top of that:
* every party member's save handoff ran **one after another**;
* a teleport arrival sat behind the loading screen's **2.2 s minimum**, plus a preload that could run to **15 s**;
* there was a rare **~90 s** save-lock wait in GAME (a race; details in row 13).

Roblox's own part is roughly 5–15 s: the teleport itself, including booting the reserved server and loading the place. It cannot be changed. Our part, for the host, was about **8–11 s typical** before. After these fixes it is about **1.5–4 s**.

## Timeline: START pressed → controlling a character in GAME

Party of N, all in the host's MENU server unless noted. "Typical" is a normal DataStore/MemoryStore day. "Scales" means the wait grows with the number of players.

| # | Stage | Where | Before (s) | After (s) | Scales? |
|---|---|---|---|---|---|
| 1 | Lobby read, after the START request arrives | `Party.luau:1904` (`registry:get`) | 0.05–0.3 | same | no |
| 2 | `ReserveServer` | `Party.luau:1491` (`_reserve`) | 0.3–1.5 | same | no |
| 3 | Launch ticket `SetAsync` (MemoryStore) | `Party.luau:1498` | 0.05–0.3 | same | no |
| 4 | Launch written to the record (`UpdateAsync`) | `Party.luau:1944` | 0.05–0.3 | same | no |
| 5 | **Save handoff**: one release write per player, each with retries `0.5·n` s (`HANDOFF_TRIES` 3) and Save's own `_awaitBudget` (≤10 s, only if the budget is empty) | `Party.luau:1334-1376` → `Save.luau:1299` | **serial**: N × 0.1–0.5 (N × 1.5+ on a bad minute) | **parallel**: max of one, 0.1–0.5 | **yes → no** |
| 6 | `TeleportAsync` call returns | `Party.luau:1396` | 0.1–0.5 | same | no |
| 7 | **Host held back by `LAUNCH_GRACE`**, then the host's own handoff and `TeleportAsync` | `Party.luau:2093-2124` (old: `task.delay(P.LAUNCH_GRACE, …teleport host…)`) | **6 + 0.3–1** | **0** (the host rides with the members; only the record's *removal* still waits 6 s) | no |
| 8 | Members on *other* MENU servers see the launch on their poll | `Party.luau:2150` (`POLL_INTERVAL` 1.0), `:2164` | 0–1 + their own (serial) handoffs | 0–1 + parallel handoffs | per server |
| 9 | **Roblox**: teleport, reserved server boot, place load | — | 5–15 | 5–15 | no (ours: none) |
| 10 | GAME waits for Main to wire `onArrival` (only if a player lands mid-boot) | `Party.luau:1081` (0.25 s polls, cap 60) | usually 0 | same | no |
| 11 | Launch ticket read: GetAsync, retried `0.75·n` s if it is not visible yet | `Party.luau:431-443` | 0.05–0.3; on a miss **up to 7.5** before the TeleportData fallback | 0.05–0.3; on a miss up to 4.5 (no sleep after the last read) | no |
| 12 | Client loading screen: `IsLoaded` (≤20), `PreloadAsync` (≤15), **`MIN_TIME` 2.2**, fade 0.6 | `LoadingScreen.client.luau:748`, `:854`, `:224` | 2.8–5 typical, up to 15+ | after a teleport: IsLoaded + preload (≤6), no minimum, fade 0.6 → 0.6–3 | no |
| 13 | GAME save load (`_acquire`). This does NOT hold control (GAME shows only a strip), but cosmetics and outfit wait for it | `Save.luau:920`, backoff `:986` (0.8·n, cap 5), `LOCK_WAIT_CAP` 105 (`:112`) | 0.1–0.5; **~90 s** if a MENU write re-stamped the lock after the release (race below) | 0.1–0.5; race closed | no |
| 14 | `_arrivalFallback`: 25 s, **only** when there is no ticket AND no TeleportData | `Party.luau:1092` | rare | unchanged (see below) | no |
| — | `TeleportInitFailed` retries: `1.5·tries` s (3, 4.5) | `Party.luau:1445` | only on a failed teleport | same | per failure |
| — | The run starts on the **first** arrival (PREP 12 s). GAME never waits for "all members arrived" | `Party.luau:1065` → `Round.luau:302` | not a hold | same | — |

**Host, typical, ours only.** Rows 1–7 + 11 + 12:
* Before: about 0.5–2.5 (server calls) + up to N × 0.3 (serial handoffs) + 6.3–7 (grace) + 0.1 + 2.8–5 (splash) ≈ **10–15 s**.
* After: about 0.5–2.5 + 0.3 + 0.1 + 0.6–3 ≈ **1.5–6 s**.

## The top three causes

1. **The host's fixed 6 s `LAUNCH_GRACE`** (`_actOnLaunch`). This is the party-only one, and the reason solo felt faster. It also put the host into a PREP that was already counting down.
2. **The loading screen after a teleport: about 2.2–5 s.** That is the 2.2 s `MIN_TIME` floor plus the preload, on a player who has just watched Roblox's teleport screen. A slow preload could run to 15 s.
3. **Serial save handoffs: N × 0.1–0.5 s**, more on a slow DataStore minute (each retry 0.5–1.0 s). This was the only wait that grew with party size. It also stacked with any budget wait.

Honourable mention: **the in-flight-write lock race**, ~90 s. It is rare, roughly 1–2 % of handoffs (an autosave every 30 s against a write lasting a fraction of a second). When it hits it is the worst of all. She would see her save "still closing" in GAME, with no outfit, for a minute and a half.

## What changed

* **Host rides with the members.** `src/server/Services/Party.luau:2093-2124`. The host goes in the same handoff batch and the same `TeleportAsync` as the members here. Only `registry:remove(code)` still waits `LAUNCH_GRACE`. The grace was there so that members on other MENU servers can still read the launch. That window is unchanged, because the host leaving never touches the record:
  * `_teleport` clears `byPlayer` first, so PlayerRemoving does not call `leave()`;
  * the launch write set a 120 s TTL;
  * launched records are already hidden from browse, quick match and join-by-code.

  If the host's MENU server empties and closes before the delayed remove runs, the record lives out its TTL, which only helps a late member. The header comment (`:47-50`) now says so.
* **Parallel handoffs.** `Party.luau:1334-1376` (`_send`). Each player's handoff (with its own 3 tries) runs in its own thread, and `_send` waits on a counter like `Save:flushAll`. There is no deadline: going without an answer would teleport an unreleased profile. The rule is unchanged: only a player whose handoff said `true` goes, and the rest go to `_handoffFailed`.
* **The lock race is closed.** `src/server/Services/Save.luau:1191-1258` and `:1309-1313`.
  * `handoff` marks the profile `__handingOff` before its release write.
  * Any non-release write (autosave, debounced `_saveSoon`, a retry after backoff) checks again before the budget wait, after it, and **inside the UpdateAsync transform**. If the profile is handing off or handed off, the write stands down and returns false, with `dirty` kept.
  * Nothing is dropped: the release write re-reads every field live, and a failed handoff clears the flag so `reclaim` and later writes work. Before this, a write already in flight could land after the release, stamp this server's lock back on, and never refresh it. GAME then waited until the lock went stale at 90 s.
* **Ticket read** (`Party.luau:440`). There is no 3 s sleep after the last miss now; it only delayed the TeleportData fallback.
* **Loading screen after a teleport.** `src/replicatedfirst/LoadingScreen.client.luau:225-240`. When `GetLocalPlayerTeleportData()` is non-nil, `MIN_TIME` is 0 and a stalled preload is given up at 6 s instead of 15. A fresh join is unchanged; that splash is still "part of the game". This also applies to the lift home to the MENU. It is one file in both places.
* **Timing lines.** `[Party:timing] unix=<ms> +<s> <label>: <stage>` at every server stage (`Party.luau:149-164`). `Config.PARTY.TIMING_LOG = true` was appended at the end of `src/shared/ConfigLate.luau`, before its final `end`. Set it to false to silence. The ticket carries `atMs`, so GAME logs START→landing across servers. The client prints `[LoadingScreen] done in X s after a teleport (a/b preloaded)`.
* **Tests** (`src/server/Dev/Tests/SaveSafety.luau`):
  * "2b. a write already in flight when the handoff releases does NOT put the lock back". It fails on the old code.
  * "Party: a party's save handoffs run in parallel, and each still decides alone".

## What I didn't change, and why

* **`Config.PARTY.LAUNCH_GRACE`'s comment** (`Config.luau:853`) still says "before the host goes". Config is append-only for us. It now means "how long the launched record is kept before the host's server removes it".
* **`_arrivalFallback`'s 25 s.** It only runs with no ticket *and* no TeleportData, so there is no roster to say who is coming. Starting sooner could start a run for one of four. It is rare enough to leave.
* **Members on other MENU servers** still notice the launch on a 1 s poll. MessagingService would shave ≤1 s and add a service to fail (Party's header explains why polling was chosen).
* **GAME save lock waits for a live MENU lock** (`LOCK_WAIT_CAP` 105). These are only reachable now if a handoff is skipped. Shortening the cap would weaken the FAULT HUNT rule ("unknown is not gone"), so it is untouched.
* **Outbound teleport GUI.** The MENU does not call `SetTeleportGui` for the trip to the floor, so the teleport shows Roblox's default screen. It is cosmetic, not time. It's MenuController/UI, other lanes.
* **The FAULT HUNT "silent teleport hang"** (a handed-off profile with no TeleportInitFailed) is still documented-only. It is not a speed issue.

## Live two-account test (publish both places first)

Account A hosts, B joins by code. Run it twice: once with both in one MENU server (B uses "Join" on A from the Roblox app), once with them in different servers. Then run a solo for comparison.

Read from the dev console (F9), Server log on each side:

**MENU** (A's server; B's too when they are separate):
* `PARTY <code>: START pressed`: zero for the `+s` column.
* `ReserveServer answered` and `ticket write answered`: should be < 1.5 s together.
* `launch written to the lobby record`.
* `acting on launch: 2 member(s) here, host included`: same-server case. A should no longer get a separate later teleport.
* `handoffs done (N player(s))`: should be about one DataStore write after the previous line, not N.
* `TeleportAsync returned (Roblox's part starts here)`.

**GAME:**
* `ARRIVAL: <name> is in the GAME server`, once per player. A and B should be within a second or two of each other. Before, A was ~6 s behind.
* `ticket read ok` and `first landing X s after the MENU reserved the server (wall clocks)`: X is roughly Roblox's share plus the handoff.
* `starting the run (ticket)`.
* `[Save] loaded <name>`: should follow arrival within ~1 s. A "locked by another server; waiting" line here is the race coming back.

**Client** (F9, Client log, on each account):
* `[LoadingScreen] done in X s after a teleport`: expect ≤ 3 s typically.

Total ours ≈ (MENU `TeleportAsync returned` +s) + (GAME ticket read) + (client splash). Roblox ≈ `first landing X` minus the MENU handoff/teleport stages. Wall clocks can skew by a second or so between servers.

## Suites to run

`hook:Invoke("tests","run", …)`:
* **SaveSafety**: handoff, 2b, both Party `_send` tests, LIVE 1–9 lock rules.
* **Matchmaking**: start / launch / registry.
* **LobbyReturn**: the way back uses `_send` too.
* **FaultHunt**: `_arrival`, registry unknowns.
* **Purchases**: `commit` now also stands down while a handoff is in flight, and `NotProcessedYet` is the safe answer.
