# Pre-live audit, 2026-10-22

Read-only. No file under `src/` was edited and no Studio MCP tool was used. Scope: the problems that only show up in a live server (§23–§31 work plus the paths it touches). Severity: **BLOCKER** (breaks live or loses data), **SHOULD FIX** (wrong live, low risk to fix), **NICE**.

**Bottom line: no BLOCKER found.** Nothing dev-only runs for normal players, no Robux or badge call can fire with id 0, loans never reach the profile, and the only user-typed text that others see (the Floor Boss nameplate) is filtered. The items below are for after this publish.

---

## 1. Studio-only gates, dev tooling, PlaceRole

**Clean (checked line by line):** every `IsStudio()` site outside `Dev/Tests`, 69 of them.
- Probes (`BS_GolfProbe`, `BS_HoopProbe`, `BS_PuttProbe`, `BS_GolfPoses`, `BS_MobileHudProbe`, the PromptStyle `Preview`, the CameraBeat probe, `BS_ProbeSkipTutorial`): created only in Studio.
- CornerLint watch/serve (`CornerLint.luau:413/456`) and CornerProbe (`CornerProbe.luau:392`): Studio only. GuiDump, GuiAudit and FullBleed are required only by CornerProbe.
- `BS_Debug` (`Main.server.luau:552`), Studio auto-start (`:1871`), the NpcFactory mannequins, the GolfShot Heartbeat fallback: Studio only.
- QA corner: `Dev/Tester.luau:494` `qaAllowed(IS_STUDIO)` on the server and `UI/Tester.luau:267` on the client.
- Studio-only service calls (devGrant, devGrantPass, devReset, devDropRuns, devFire/devTip, debugTake, Spectacle dev, Wardrobe.devLend): each guarded inside its own service.
- `Purchases:_devOwns` (`Purchases.luau:190`) checks `isStudio()`, so a Studio dev pass grant can never count live.

**Dev panel allow-list (live):** `DevPanel:_authorised` (`DevPanel.luau:572`) and `DevGate.isDev` (`DevGate.luau:36`) apply the same rule: Studio, or `Config.DEV.USER_IDS = {OWNER_USER_ID}` (the owner), or group OWNER_GROUP_ID rank ≥ `MIN_RANK`.
- Destructive actions also need DevGate: Studio, or a private server whose players are all devs.
- Tester loans and moves go through `_guard`, which calls `_authorised`. Tool loans also need `_gate`.
- New 10-21 rows (`bath.*`) are `mutates = true, studioOnly = true`.

| Sev | Where | Finding | Fix |
|---|---|---|---|
| SHOULD FIX | `shared/Config.luau:2309` | `MIN_RANK = 254`, so every **group admin (rank 254)** gets the dev panel live: hello, the INFO reads, the TESTER loans (any Robux suit on herself), golf/hoop shortcuts, teleports. That is not "owner only". | `MIN_RANK = 255` (the group owner, which is her); or `GROUP_ID = 0` to rely on `USER_IDS` alone. Both DevPanel and DevGate read it. |
| SHOULD FIX | `client/MoneyMoments.client.luau:37` | Gated on `isGame()`; the server half (`Services/MoneyMoments.luau:745`) uses `isGame() or not canTeleport()`. In a Studio playtest (MENU role) the bell prompt, the rain/band/round cards and the desk-shop repaint client **never run**, so they have never been exercised in Studio. This is the same class as the old Purchases/OfficeGames gate bug. Live GAME is fine. | `if not PlaceRole.hostsFloor() then return end`. |
| SHOULD FIX (rare) | `shared/PlaceRole.luau:110` + `Main.server.luau:1806`, `Purchases.client:45`, `OfficeGames.client:37`, `Showroom.client:30`, `MoneyMoments.client:37`, `Travel.client:26` | `hostsFloor()` is fixed at boot. A **live MENU server that falls back to a local run** (`Party:_localLaunch` on a ReserveServer failure, `Party.luau:2035/2176`, or a failed teleport, `:1482`) runs the day **without** vending BROWSE, the office games' client, THE SHOWROOM (server and client) or the money moments. The run still works; those floor features are simply missing. | Set a replicated flag when a local run starts (`workspace:SetAttribute("BSFloorHere", true)` in `_localLaunch`). Make `hostsFloor()` return true when it is set, and have each gated client wait on `GetAttributeChangedSignal` instead of returning at boot. The server Showroom starts on the same signal. |
| NICE | `Dev/Tester.luau:120-127` vs `Inventory` bag | A loaned tool that overflowed into the BAG survives a respawn (the bag is kept), but Tester forgets the loan on CharacterAdded, so END LOAN no longer takes it back. This only affects the dev herself. | On CharacterAdded, call `_returnTool` for each loaned id before clearing `toolLoans`. |

## 2. Robux (every SKU id is 0)

All rows in `Config.ROBUX` have `id = 0`: the 5 passes and SIGNING_BONUS (`Config.luau:1782-1820`), PROD_SNACK and PROD_ROUND, and PASS_DESK_MOVES, BUNDLE_EXECUTIVE, PROD_RAIN, PROD_BAND, PROD_BELL (`ConfigLate.luau:1048-1069`), plus PASS_COURSE (`ConfigLate.luau:3165`). The 13 badges are also id 0 (`ConfigLate.luau:915-939`).

**No prompt can fire with id 0.** Every `PromptProductPurchase` / `PromptGamePassPurchase` sits behind `Config.robuxOnSale(row)`, which requires id > 0 and a delivering SKU (`Config.luau:2824`):
- `MenuController.client:645` ("Not on sale yet");
- `MoneyMoments.client:65` (toast);
- `Purchases.client:121` (the vending panel: "Not on sale yet", or the Studio free grant).
- The server ownership check never asks for an id-0 pass (`ownsPassCached` reads only the cache and dev grants).
- `Retention:_award` returns when the id is ≤ 0 (`Retention.luau:303`).

**What a live player sees:**
- The MENU shop's Robux cards read **NOT YET** (`SOON` state, `ShopKit.luau:964`), and the Robux section follows `robuxLive()`.
- The vending Robux row reads **NOT YET** (`VendingPanel.luau:416-424`).
- Desk shop and machine panel cards read SOON.
- The bell prompt says not on sale.
- The LEAVING DO cake card is skipped live (`MoneyMoments.client:193`).
- THE SHOWROOM shows a Robux item's price as "ROBUX" with no BUY (`Showroom.client:197-203`), and the server refuses it (`Showroom.luau:240`).
- The golf course pass is never owned, so its looks never show. Nothing breaks and no error.

No finding. (When ids land: paste the id, and `robuxOnSale` turns each one on by itself.)

## 3. Data safety

**Loans never persist.** THE SHOWROOM's TRY ON and the TESTER both use `Wardrobe:lend`, which writes only `self.devLent` (memory).
- `Save:equippedOf`, `ownsCosmetic`, loadouts and `_write`'s payload all read the profile, never `devLent` (`Wardrobe.luau:1610-1650`, `Save.luau:1144-1190`).
- A loan is cleared on leaving, respawn (Showroom `CharacterRemoving`), walking away (30 studs), or after 45 s.
- HOLD ONE (the cigar/cider) is the station's daily lend, not a purchase.
- Golf looks and golf/putt luck write nothing to Save. Luck is run-only (`Golf.luau:1180-1260`).
- The hotbar bag is session-only: real Tools, no Save field.
- `Retention:_award` skips read-only profiles.

**Purchases persist once.** `Save:buyCosmetic` refuses "Already owned", so a double CONFIRM is harmless; it then dirties and `_saveSoon`. Robux receipts check `canCommit` before granting (`Purchases.luau:281`), which is false after a handoff.

| Sev | Where | Finding | Fix |
|---|---|---|---|
| SHOULD FIX | `server/Services/Save.luau:1841` (`buyCosmetic`); also `equip` :1865, `setPlate` :1982, `addCash` :1621; reached from `Showroom.luau:242` and the MENU shop | **Cash writes are accepted after the teleport handoff.** `Save:handoff` writes, releases the lock and sets `__handedOff`; from then on `_write` refuses (`:1148`). But `buyCosmetic` never checks it, so the same applies to any Cash write made after the handoff. GAME at run end: the LOBBY phase, then RETURN_HOLD 4 s, then the handoff, then 2-5 s of teleport while THE SHOWROOM is still open. A BUY in that window says "Purchased", takes the Cash in memory and applies the look, but **is never saved**: the MENU loads the pre-buy profile. The same happens in the MENU between START's handoff and the teleport. No Cash is lost; the purchase silently vanishes. | At the top of `buyCosmetic` / `equip` / `setPlate` / `saveLoadout`: `if p.__handedOff or p.__handingOff then return false, "On your way out. Buy it in the lobby." end`. A one-liner, `Save:canCommit(plr)`, would also do it. |
| NICE | `client/UI/Payday.luau:785` (`paydaySeen`) | If the paycheck is closed **after** the handoff, `seen = true` is not written, so the MENU shows the same sheet once more. That is a double SHOW, not a double PAY: Cash is paid once, by `awardRun` on the GAME server at COLLAPSE/CASHOUT (`Main.server.luau:1014`), and the MENU only reads `lastPay`. | Acceptable. Optionally pass `lastPay.at` in the return teleport data and skip a sheet with that `at` in MENU. |

## 4. Two places

| Sev | Where | Finding | Fix |
|---|---|---|---|
| NICE | `client/UI/Payday.luau:610` `KEEP` | In GAME, a paycheck still up when the server sends "return" **disables the new `BS_Travel` card** (Payday holds every ScreenGui added while it shows). The player sees the paycheck until the teleport, not "BACK TO THE LOBBY". The MENU then shows the sheet again (unseen). Harmless, but the lift card never shows in that case. | Add `BS_Travel = true` to `KEEP` (its DisplayOrder 1000 already sits above 95). |
| NICE | `Golf.luau:1220` + `IntermissionActivities.WINDOW` (LOBBY) | The live MENU server builds the whole course (257 parts, a 1 Hz watcher) for players who are frozen in the menu. Its movers step on every menu client while the course is in camera view. | In `_setOpen`, keep it closed when `PlaceRole.isMenu() and PlaceRole.canTeleport()`, unless she wants it visible behind the menu. |
| — | Showroom | Server and client are both `hostsFloor()`: GAME live, MENU in Studio. BUY in GAME is fine (the GAME server holds the lock). | — |
| — | Bathroom, CityKit/CityView | These run in both places. They are inert and harmless in MENU. | — |

The paycheck is paid once, on the GAME server, and only shown in MENU, so there is no double pay (above).

## 5. Live-only APIs and text filtering

**Filtering is complete.**
- The only player-typed text shown to others is the Floor Boss nameplate. It is filtered with `FilterStringAsync(…, PublicChat)` + `GetNonChatStringForBroadcastAsync` before it is stored, again (cached) whenever it is shown, and it falls back to DisplayName if the filter fails (`Passes.luau:106, 309-377`).
- Lobby codes come from a fixed server alphabet and are validated (`validCode`). Typing one only joins.
- REDEEM CODE text is never shown to anyone.
- The dev panel box is dev-only.
- Other names shown are Roblox Display/Usernames.

**Live services:**
- **MemoryStore:** Quick match is pcall'd, a failed scan falls back to create, at most 3 joins are tried, and the client gives up after 15 s.
- **TeleportService:** TeleportInitFailed is handled (retry, then reclaim + kick in GAME / local run in MENU).
- **DataStore:** the session lock and handoff are unchanged. The one gap is §3.
- **Marketplace and Badges:** see §2.

No finding beyond §3.

## 6. Performance (scales with players)

| Sev | Where | Finding | Fix |
|---|---|---|---|
| SHOULD FIX | `server/Services/Chase.luau:109` → `SetPieces.luau:921` | **Every re-plan rebuilds the whole nav grid.** `sp:_nav()` is 19×22 = 418 `_spotClear` calls (a box overlap plus a raycast each). Chase re-plans whenever the player drifts 2.5 studs, checked every 0.3 s, so a running player costs about 3 grid builds a second, roughly 2,500 spatial queries a second per chasing NPC, for up to 25 s. Six callers (the GRR bear, the firefighter, the HR rep, the officer, the ghost, the briefcase collector) can each chase a different player at once in a full server. | Build the grid once per `Chase.run` and reuse it. Rebuild only after a `_standOff` failure or when the `o.nav` bounds change (cache by bounds, refresh at most every ~2 s). `_standOff` already re-checks the end spot live. |
| NICE | `client/CityView.client.luau:505` | LOW EFFECTS only lowers the traffic rate. The ~969 parts / ~107k tris are always built, on every client in **both** places, and "in view" is a view cone with no occlusion, so cars behind walls still step. The cost is O(30) a step, but memory on low phones is the open question (WORLD §4.5). | When `Quality.isLow()`, skip the haze ring and the fourth layer; in MENU, build only what the menu camera sees. |
| NICE | `server/Services/Putt.luau:187-218` | The seat guard runs at 5 Hz over every player × every green bounding box × every seat, rebuilds the seat list each tick, and listens to `Workspace.DescendantAdded` server-wide. It is cheap at 8 players. | Return early when no player qualifies and no seat carries `BSPuttGuard`. |
| — | Golf | The server watcher runs at 1 Hz. One stroke is one ~2-3 KB InteractEffect with the 30 Hz roll; the client movers were already culled (§26). | — |

## 7. Assets

Method: every 8-16 digit id in `src/` (tests excluded) was looked up on Roblox's public asset-details API to read its creator. Results are in the table below.

Results (335 ids):
- 50 audio are Beacon Production (the group); 80 are Roblox-licensed libraries (ProSoundEffects 75, APMOfficial 3, DistrokidOfficial 2); 3 are Roblox; 20 are public uploads by other creators.
- Images, meshes and models are group-owned, except **one** (below).
- The rest are public catalog items, the Roblox R15 animations, a few false positives (`1760000000`, `20261001`, `20261021`, `1073741823`, `4294967296`) and bundle ids (the 404s, expected).

| Sev | Where | Finding | Fix |
|---|---|---|---|
| SHOULD FIX | `client/UI/Terminal.luau:261` `WIN_HALFTONE = "rbxassetid://104439319075808"` | Owned by **the owner (User)**, not the group ("quelly8", 2026-08-30). In the group-owned places it renders **blank** live: the terminal's spinning halftone behind the WIN splash disappears. | Re-upload the PNG under the group (`tools/roblox_assets.py upload …`) and paste the IMAGE id. Or point it at the group's `SS_UI_halftone_round` (decal 78634556118109; resolve its image id in Studio). |
| NICE | 20 public-upload sounds by other creators (the hoop swish/rim, cup drop, shredder, slime, vending shake …; `docs/notes/SOUNDS_2026-10-18.md`) | These load today (§25 and §31 PreloadAsync Success). The risk is only that the uploader later deletes the clip or makes it private, and it goes silent. Each one has a PSE alternate already listed. | No action now. If any goes quiet, swap in its OPTION B. |
| NICE | `NpcFactory.luau:242` `cat_tail = 131236055012882` | The asset API returns 400 (likely removed from the catalog). NpcFactory already skips a piece that fails, so that NPC just has no tail. | Replace it or drop it. |

No other personally-owned asset was found. The bathroom set is mostly PSE. Three of its clips are public uploads by other creators: the two hand-dryer clips (Nighty_studio7 110306510816849, PokemonRubyBlox 138634086098479) and the glitter clip (group "Little Body Big Heart." 117011707307950). They are covered by the NICE row above.

## Other (NICE)

- **The prompt switch has three owners.** `Showroom.client:289`, `VendingPanel.luau:482` and `Payday.luau:701` each save and restore `ProximityPromptService.Enabled` themselves. Out-of-order closes (for example the showroom card auto-closing under an open paycheck) can leave **every prompt off** for that player until a teleport or rejoin. Fix: one tiny shared `PromptGate.hold(key)` / `release(key)` (prompts are on while no key is held).
- **The hair flap may no-op.** `BathroomGags.client` writes `AccessoryWeld.C0`. With the Avatar Joint Upgrade, check that accessories still use an `AccessoryWeld` (a RigidConstraint would make it silently do nothing).

---

## The short list

**BLOCKERS:** none.

**SHOULD FIX** (after this publish, in this order):
1. `Save.luau:1841` (+ equip/setPlate/saveLoadout): refuse Cash writes once `__handedOff` / `__handingOff` is set. Otherwise a showroom or shop BUY in the teleport window says "Purchased" and is never saved.
2. `Terminal.luau:261`: the WIN halftone image `104439319075808` is owned by her personal account (the owner), so it is blank live. Re-upload it under the group and paste the new id.
3. `Config.luau:2309`: `MIN_RANK = 255`, so the live dev panel is owner-only (254 lets group admins in).
4. `Chase.luau:109`: build the nav grid once per chase, not on every re-plan (~2.5k spatial queries/s per chaser).
5. `MoneyMoments.client.luau:37`: gate on `hostsFloor()`, not `isGame()` (Studio never runs it).
6. `PlaceRole.hostsFloor()`: make it true when a live MENU falls back to a local run, so vending BROWSE, the office games, THE SHOWROOM and the money moments exist there.
