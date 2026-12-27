# FAULT HUNT 2026-10-11: the same faults, everywhere else

This was a code-only pass. Nobody opened Studio and nothing was uploaded. The starting point was the live save/lock bug
(docs/notes/LIVE_BUG_2026-10-11.md). The rest of the code was searched for the six fault patterns found that day. Every edit
passes `tools/syntaxcheck.luau`. Every edit carries a `FAULT HUNT 2026-10-11` comment. Line numbers are as of this pass.

New test suite: **`FaultHunt`** (`src/server/Dev/Tests/FaultHunt.luau`, 10 tests). It was written without Studio and
has not been run yet.

## 1. Studio writing to live persistent data

| Where scanned | Finding | Severity | Fix |
| --- | --- | --- | --- |
| **Save**: profile store, backup, the lifetime / v2 / solo / group boards (`_pushLeaderboard`, `_pushModeBoard`) | Already read-only in Studio (LIVE BUG fix). | — | — |
| **Retention**: weekly boards (`onRun`) | Already skips `__readOnly`. | — | — |
| **Retention: BadgeService** (`_award`, Retention.luau:~305) | A Studio playtest awarded REAL badges, which are permanent on the account. The triggers are rubbing the bull, saying gg, finishing a probe run, and so on. Every badge id is 0 today, so this is latent until the ids go in. | Low now, Medium once ids land | `_award` returns early for a `__readOnly` profile or a `readOnly` Save. The key is still earned for the session. Test **FaultHunt/Retention**. |
| **Party: lobby registry** (MemoryStore `BrokeStreetLobbies_v1`, `Registry.new`, Party.luau:~150) | A Studio session with API access registered its lobbies in the LIVE registry. Real players saw the tester's lobby in BROWSE. QUICK MATCH dropped real players into it, and a host in Studio can never teleport them. Studio's QUICK MATCH could also join a real player's lobby. A lobby left behind by Stop stayed listed until RECORD_TTL. | **High** while agents playtest | `studioKeepsLobbiesLocal()`: Studio uses the in-memory registry unless `Workspace.BS_StudioWritesLive = true`, the same opt-in as Save. Test **FaultHunt/Studio keeps lobbies in memory**. |
| **Party: launch tickets** (`BrokeStreetLaunch_v1`) | Only written after ReserveServer, which Studio can't do. `selfTest` writes one synthetic key with a TTL and then deletes it. | — | Left as is. |
| **Purchases**: ProcessReceipt | In Studio a receipt is granted into the read-only profile and `commit` answers true. That is consistent with Save's rule, because Studio test purchases are free. | — | — |
| **Analytics** | Already sends nothing in Studio. | — | — |
| MessagingService, other DataStores, HttpService | None in the code. | — | — |

## 2. Wait-then-kick and wait-then-give-up

| Where scanned | Finding | Severity | Fix |
| --- | --- | --- | --- |
| **Purchases `_onPlayerAdded`**: owned-pass delivery on join (Purchases.luau:~196, ~505) | It waited `PROFILE_WAIT = 10 s` for the profile. A load now often takes longer: Save waits out a lock for up to 105 s, then retries. Past 10 s, the pass contents (BUNDLE cosmetics) and the pass listeners were never delivered for the whole session. The listeners cover the Passes service: Robux suits, gold gun and corner desk. | **High** for paying players on a slow load | `_waitForProfile(plr, cap)`. The join path waits up to `JOIN_PROFILE_WAIT = 180 s`. The receipt path keeps 10 s, because NotProcessedYet is safe and Roblox delivers it again. Test **FaultHunt/Purchases**. |
| **Party `_arrival`** (GAME): the onArrival handler | Party.new connects PlayerAdded. Main registers `onArrival` about 900 lines later, after many service builds. A player arriving in that gap set `arrivedRun = true` on the "NO onArrival HANDLER" branch, and the run never started: a dead floor. | Medium (a race at GAME boot) | `_awaitArrivalHandler()` waits up to 60 s for Main, in `_arrival` and in `_arrivalFallback`. Test **FaultHunt/Party arrival**. |
| **Travel.client** (GAME "BACK TO THE LOBBY" card) | `_handoffFailed` re-sends `return` every 10 s, up to 3 times, and every send stacked another full-screen ScreenGui. | Low | Destroys the old `BS_Travel` before building a new one. |
| Party `_teleportGaveUp` (the GAME kick), `_handoffFailed`, TeleportInitFailed retries | Sound. The kick says why, the profile is reclaimed first, and transient results are retried with the same options. | — | — |
| **Not fixed: a silent teleport hang** | After a handoff, a TeleportAsync that neither completes nor fires TeleportInitFailed leaves the profile `__handedOff`: unsaved, and with no lock. Nothing reclaims it. Roblox normally fires the failure event. A watchdog would kick in the GAME role, which is too risky to add blind. | Low | Documented only. Candidate: reclaim if `pending` is still set 60 s after TeleportAsync, MENU role only. |
| Analytics "Joined" `NEW_WAIT = 20 s` vs a load of up to 105 s | Unknown counts as new by design (the Analytics suite asserts it). Analytics only. | Low | See §3. |

## 3. Trusting data before it has loaded

| Where scanned | Finding | Severity | Fix |
| --- | --- | --- | --- |
| **Main: owned tools** (`save:onChanged` ownedTools baseline, Main.server.luau:~779) | Ownership is enforced live (ConfigLate). The spawn kit runs at CharacterAdded + 0.4 s. On join the character usually spawns before the profile has loaded, so the kit saw "owns nothing". The first profile sync then only set a baseline ("the spawn kit handles it"), so the player had an **empty hotbar until the next respawn**. In the GAME place that is usually the whole run. | **High** (owners of snacks, gun and so on lose them per session) | On the first sync, if the profile owns tools and the character exists, run `interactables:_giveTools` again (deferred). It skips anything already carried. Test **FaultHunt/Interactables** (the kit run twice gives no duplicate). |
| **Analytics `isNewFn`** | A failed load's blank (`__noSave`, 0 runs) answered "new", and `_isNew` caches that for the session. A veteran whose save failed and was then recovered went through the whole onboarding funnel. | Low (numbers only) | `Impl.newnessOf(p)` returns nil for `__noSave`. Test **FaultHunt/Analytics**. |
| Retention: login streak, daily challenges, career claim, badges, weekly | `_profile` already refuses `__noSave` and `__handedOff`. The first-load pass runs on the recovered real profile. | — | — |
| Save `awardRun` / Payday | On a `__noSave` blank the payout is lost, but nothing could be saved anyway. Recovery normally swaps in the real profile within 60 s, long before a run ends. | Low | Documented only. |
| Purchases receipt | Waits for a profile. `canCommit` refuses `__noSave` and `__handedOff`. | — | — |
| Client: Menu, MenuCareer, MenuRetention, Payday, Audio, TradingTerminal | Guarded on `view.loaded`, or harmless (default volumes). The menu is hidden while loading. The shop with an unloaded profile shows nothing owned, but it can't be opened then. | — | — |

## 4. Over-broad error classification

| Where scanned | Finding | Severity | Fix |
| --- | --- | --- | --- |
| **Party `Registry:get`** and its callers `_poll`, `start` and `hello` (Party.luau:~240, ~1313, ~1561, ~1679) | A failed MemoryStore read returned nil, which means "lobby gone". It also started a 30 s in-memory window, during which every live lobby read as nil. One throttle therefore made `_poll` drop **every player on that server out of their live lobby** ("That lobby closed"). The host pressing START got "That lobby no longer exists". | **High** for group play | `get` returns `(value, unknown)`. `_poll` skips unknown codes, `start` says to try again, and `hello` leaves the lobby alone. Tests **FaultHunt/Registry:get**, **FaultHunt/Party poll**. |
| **Party `Registry:set`** | A heartbeat during a blip put the lobby in `mem`. `update` prefers `mem`, so the lobby stayed in memory for good: other servers saw it expire and their members were dropped. | Medium | A successful live `set` clears the `mem` copy. Test **FaultHunt/Registry:set**. |
| **Save `_nameFor`** (Save.luau:~2170) | A failed `GetNameFromUserIdAsync` was cached as "User 123…" for the life of the server, on every leaderboard. | Low | Only real names are cached. A failure is retried after 60 s. `deps.nameOf` is the test seam. Test **FaultHunt/Save**. |
| Save `isConfigError` | Fixed earlier today. | — | — |
| Purchases `_askOwns` | An unknown answer is not cached as "no". | — | — |
| DevPanel / DevGate rank cache | A failure is retried (RANK_RETRY / RANK_TTL). | — | — |
| RobuxPrice | A failure keeps the last price and retries later. | — | — |
| Registry `_fail` | Any error still starts a 30 s in-memory window. That is acceptable now that "unknown" is no longer read as "gone". | — | — |

## 5. Math and UI patterns

A read-only sweep of the client, then verified by hand.

| Where | Finding | Severity | Fix |
| --- | --- | --- | --- |
| **CameraBounds.client.luau:158** | The pull-in margin was capped by the camera distance, not by the hit distance. With a wall less than 0.6 studs from the focus, the lens was put past the focus, inside the player's head. | Medium (backed against a wall) | `math.min(MARGIN, hit.Distance)`. Client only, no seam. |
| **Interact.client.luau `drawCounter`** | Ran every Heartbeat for every cash counter, idle ones included: a money format and three text writes each. The same pattern as the wall tickers. | Low (perf) | Redraws only when the whole-dollar number changes. |
| **Spectacle.client.luau:134** | The sweep step count was computed from a rad→deg round trip, so 105, 210 and 255 degrees came out one step high, unlike the dev test. Live uses 220, which is unaffected. | Latent | Computed from the raw degrees. |
| **Faceplate.luau:377** | The typewriter went byte by byte, so a dash or curly quote would show broken bytes. The post text is ASCII today. | Latent | Steps by utf8 character. |
| **CallCard.luau `spaced`** | `gsub("(.)")` letter-spacing. Only "INCOMING CALL" today. | Latent | utf8.codes. The ASCII output is identical. |
| **ShopKit.luau:2877**: the gold gradient on the REDEEM TextButton | Tints the button's own (dark) text gold-brown. | Cosmetic | **Left.** Changing it is a visual change, which the owner should see first. Fix when wanted: the Menu `btn()` Caption-child pattern. |
| **ShotFraming.luau:171 / :210** | A 0.3 floor can put the lens behind a hit closer than 0.4 studs, and `minDist` at :171 does nothing. :171 is test-only; :210 runs live (Spectacle). | Low | **Left** (staging cameras; needs eyes in Studio). |
| **HoopShot.client.luau:611** arc preview | About 72 raycasts and 26 dot writes per frame while charging, with no caching. | Low (perf, only while aiming) | **Left.** Candidate: skip when aim and power haven't changed. |
| HoopShot :846, :875; Bodies / SpeechBubble width by `#text` | Minor geometry and byte-width issues. | Cosmetic | Left. |
| Tutorial ring on hidden buttons | `Tutorial.shown()` already walks Visible up the parent chain and checks ScreenGui.Enabled. | — | — |
| Input-swallowing overlays | None. Every scrim or overlay is hidden, disabled or destroyed on close. | — | — |
| Other UIGradients (MenuCareer, MenuRetention, Payday, Theme.slab, SpeechBubble, PromptStyle) | All on Frames, or on buttons with empty text. | — | — |

## 6. Teleport races and per-player state

| Where scanned | Finding | Severity | Fix |
| --- | --- | --- | --- |
| Party arrival before Main is ready | See §2. | Medium | Fixed. |
| TeleportData trust | The ticket is the authority. TeleportData is a fallback whose names are re-read from real Players. Accepted: a hand-edited TeleportData can only choose the difficulty when the ticket read fails. | Low | Documented. |
| PlayerRemoving during a teleport | Save `_release` refuses `__handedOff`. Party, Retention and Analytics clear their per-player tables. | — | — |
| Per-player tables (a scan of every `self.X[player] =` in the services) | Everything is cleared on leave or reset per run, except: Save `saveStates` (one string per player who ever joined the server, negligible), `nameCache` / `backedUp` (intentional), and the Interactables hoop luck log (intentional anti-reset). | Negligible | Left. |
| Purchases `applied` (one entry per PurchaseId, never cleared) | Negligible growth. Keeping it is what makes a re-delivery safe. | — | Left. |

## Suites to run

1. **FaultHunt** (new, 10 tests). The Studio-registry test needs a fresh Play, because the running server's registry is built at boot.
2. **Matchmaking** and **SaveSafety** (the "Party: a failed save handoff" test): Party's `Registry:get` and the Studio registry changed.
3. **Purchases** and **Monetization**: `_waitForProfile` changed. The receipt test asserts the PROFILE_WAIT wait, which is kept.
4. **Retention**: `_award` changed. Its fake save has no `readOnly`, so awards still flow.
5. **Analytics**: `isNewFn` now comes from `newnessOf`. The suite's own `isNew` fakes are untouched.
6. **Hotbar**, **Spectacle**, **Terminal** (regression): Main's tool kit, the Spectacle sweep, and the client edits.

Files changed: `src/server/Services/{Party,Retention,Purchases,Analytics,Save}.luau`, `src/server/Main.server.luau`,
`src/client/{CameraBounds,Interact,Spectacle,Travel}.client.luau`, `src/client/UI/{CallCard,Faceplate}.luau`.
New: `src/server/Dev/Tests/FaultHunt.luau`, this file.
