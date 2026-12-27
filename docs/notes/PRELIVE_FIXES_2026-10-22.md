# Pre-live fixes, 2026-10-22

The fixes for `docs/notes/PRELIVE_AUDIT_2026-10-22.md`: the six SHOULD FIX items and the NICE list. **Code only.** No Studio MCP tool was used, nothing was uploaded, and no test has been run yet. Every changed file passes `stylua --syntax luau`, and every edit is marked `PRELIVE (2026-10-22)`. Line numbers are as of this pass.

**Still needed from her:** re-upload the WIN halftone PNG under the group and paste its id (item 2). Then save and publish both places.

---

## 1. A buy during the teleport window is refused (SHOULD FIX 1)

**What was wrong.** After `Save:handoff`, this server never writes the profile again. A BUY in that window (THE SHOWROOM at run end, or the MENU between START and the teleport) still said "Purchased", took the Cash in memory, and was lost on the other side.

**The fix** (`server/Services/Save.luau`):
- `:882` adds `Save.IN_TRANSIT_MESSAGE` = "The trip is under way. Try again when you land." and `Save:inTransit(plr)`, which is true while `__handingOff` or `__handedOff` is set.
- These now refuse up front, before they change anything:
  - `buyCosmetic` :1878, `equip` :1903, `redeemCode` :1936, `saveLoadout` :1976, `wearLoadout` :1994, `setPlate` :2024 and `setSetting` :2165 return `false, IN_TRANSIT_MESSAGE`;
  - `addCash` :1653 returns the balance unchanged, with a warn;
  - `grantCosmetics` :1626 returns 0 (pass contents are re-granted on every join);
  - `recordReceipt` :1575 returns false.
- `canCommit` :870 is now also false mid-handoff (`__handingOff`). A Robux receipt that lands while the release write is in flight waits for the next server (NOT_YET), so it is never half-granted.
- **Deliberately not refused** (unknown is not gone; never drop data):
  - `awardRun` / `awardRunToAll`. Main pays at COLLAPSE/CASHOUT, long before the return handoff. If a pay ever lands late, `reclaim` still writes it after a failed teleport; refusing it would drop it.
  - The Studio-only `devReset` / `devDropRuns`.
- `server/Services/Retention.luau:103`: `_profile` is also nil mid-handoff. No login, challenge or career flag can be set while its Cash (`addCash`) is refused. `claimCareer` :226 answers with the travel sentence.
- `server/Services/Passes.luau:347`: `setPlate` refuses before it filters anything.

**Callers.** No client change was needed: every caller already shows the server's sentence.
- THE SHOWROOM BUY: `Showroom:buy` sends `say` with tone `warn`.
- The MENU shop, loadouts and codes: `MenuController` shows `result.message` as `warn`. `Sfx PURCHASE` and the HOW TO USE card play only on `ok`.
- The nameplate: the plate status line.
- CAREER: the claim reply.
- Robux receipts: Purchases answers NOT_YET, and Roblox re-delivers the receipt to the next server.

No Cash is taken for a refused buy.

**Tests:** SaveSafety, `PRELIVE 1` (after test 2b). It covers:
- after a handoff, every write above is refused and leaves Cash, cosmetics, equipped, settings, plate and `dirty` unchanged;
- mid-handoff (inside the release write), the buy is refused, `canCommit` is false, and the record carries no buy;
- after a failed teleport, `reclaim` lets the same buy through, and it is written;
- a handoff whose write failed never blocks anything.

**Verify in Studio:** run SaveSafety (`hook:Invoke("tests", "run", "SaveSafety")`). By hand, in a two-place session: open THE SHOWROOM at run end and press BUY during the "BACK TO THE LOBBY" card. The card should say the sentence above, and your Cash should not move.

## 2. The WIN halftone is one Config id (SHOULD FIX 2)

- `shared/ConfigLate2.luau:20`: `Config.WIN_HALFTONE_IMAGE = ""`. The old id (104439319075808) is owned by the owner, not the group, so it drew blank live.
- `client/UI/Terminal.luau:260`: reads the id. When it is `""`, the halftone label is hidden (:2675) and the win splash skips the burst (:2740). The splash is then just the numbers; nothing looks missing.
- **She must:** re-upload the PNG under the group (`tools/roblox_assets.py upload …`) and paste the IMAGE id into `WIN_HALFTONE_IMAGE`. Until she does, Studio also shows no halftone (on purpose: Studio now matches live).

**Verify in Studio:** close a winning trade. You should see the splash without the burst. After pasting the new id, the burst should spin behind it.

## 3. The live dev panel is owner-only (SHOULD FIX 3)

- `shared/ConfigLate2.luau:27`: `Config.DEV.MIN_RANK = 255`. Config.luau is append-only, so the override lives here.
- `server/Services/DevGate.luau:35`: a new `DevGate.rankAllowed(rank)`, the one rule for both `DevGate.isDev` (:63) and `DevPanel:_authorised` (`DevPanel.luau:587`). A group rank lets you in only at `max(MIN_RANK, 255)`, so a typo below 255 can't reopen the panel to admins.
- `USER_IDS = {OWNER_USER_ID}` still lets her in. Studio is unchanged (everyone is a dev there).

**Tests:** DevPanel, `PRELIVE 3`:
- MIN_RANK ≥ 255;
- rank 254, 1 and nil are refused; 255 passes;
- she is the only USER_ID;
- MIN_RANK = 200 still refuses 254;
- Studio still authorises.

**Verify live (after the publish):** a group admin's F2 should do nothing; hers should still open the panel.

## 4. Chase builds the nav grid once per chase (SHOULD FIX 4)

- `server/Services/Chase.luau:113`: the grid is built on the first plan and reused on every re-plan.
  - After a plan that finds no stand-off spot, `nav = nil` (:133), so the next try gets a fresh grid, as every try did before.
  - A new `navKey(goal)` option rebuilds the grid when a caller's bounds change. `stats.navBuilds` counts the builds.
- `server/Services/SetPiecesMemes.luau:329`: the officer's chase passes `navKey` (its `_roamWith` bounds). A player walking out of ROAM still gets the wider grid at once, as before.
- The paths are the same: `_standOff` still checks the end spot live, and the edge cache now lives for the chase instead of one re-plan.

**Tests:** OfficeComedy chase tests.
- "follows to where she IS": `fake.navs == 1` and `stats.navBuilds == 1` across the re-plans.
- "gives up gracefully": 3 failed plans = 3 grid builds (a fresh grid after each failure).

**Verify in Studio:** GRR MONDAYS and the firefighter drill. Run in circles; the NPC should still follow your live position. `rec.chase.navBuilds` should be 1 unless a plan failed.

## 5. MoneyMoments.client's gate (SHOULD FIX 5)

- `client/MoneyMoments.client.luau:37`: `PlaceRole.waitForFloor()` (was `isGame()`). Studio, the MENU role running the day, now runs:
  - the bell prompt;
  - the FOR THE FLOOR desk-shop section;
  - the LEAVING DO card;
  - the first-purchase card.
- Grep of every client script:
  - none other gated the floor on `isGame()`;
  - `Travel.client` keeps `isGame()` on purpose (the lift card is the teleport back; a local run has none);
  - `Audio`, `HowToUse` and `SaveStatus` read `isMenu()` for menu styling, not as a floor gate.

**Verify in Studio:** the bell stand's prompt (THE BELL · SOON), and FOR THE FLOOR in the SHOP phase's desk shop.

## 6. A live MENU's fallback run gets the full floor (SHOULD FIX 6)

- `shared/PlaceRole.luau:111`: `hostsFloor()` is also true when the Workspace attribute `BS_FloorLive` is set. The new API (:120):
  - `PlaceRole.FLOOR_ATTR`;
  - `setFloorLive()`, server only;
  - `waitForFloor()`, the client gate: it returns at once, or yields until the flag goes up;
  - `whenFloor(fn)`, the server gate: never blocks.
  - `_baseOverride` exists for tests only.
- `server/Services/Party.luau:2059`: `_localLaunch` calls `PlaceRole.setFloorLive()` first, before it tells any client.
- Client gates now `waitForFloor()`:
  - `Purchases.client:45` (vending BROWSE);
  - `OfficeGames.client:37`;
  - `Showroom.client:30`;
  - `MoneyMoments.client:37`.
- Server: THE SHOWROOM (`Main.server.luau:1806`) and the bell stand (`Services/MoneyMoments.luau:753`) start through `whenFloor`.
- The golf course also opens on the flag (item 7c).
- The flag is never cleared: once a server has hosted a day, the floor features stay (they are inert in the menu). Menu players in the same server also get the floor client scripts; their prompts are off while the menu is up (PromptGate "menu").

**Tests:**
- Matchmaking, `PRELIVE 6`, simulating a teleporting MENU with `_baseOverride = false`:
  - no floor before the run;
  - a fake Party's `_localLaunch` starts the run, sets `BS_FloorLive`, and makes `hostsFloor()` true;
  - a waiting `waitForFloor` wakes, and a pending `whenFloor` runs once (a later one runs at once);
  - on a floor server, THE SHOWROOM service and the bell stand are up.
- Purchases: the VENDING test's rule now includes the flag.

**Verify (live only; it can't happen in Studio):** force a ReserveServer failure in the MENU. The local run should then have vending BROWSE, THE SHOWROOM, the bell and the office games.

## 7. The NICE items

| Item | Fix | Where |
|---|---|---|
| a. BS_Travel under a paycheck | `BS_Travel = true` in KEEP. The lift card shows over a paycheck still up at "return". | `client/UI/Payday.luau:614` |
| b. Paycheck shown twice | Closing a sheet stores its `at` in a teleport setting (`BS_PaydaySeenAt`, `TeleportService:SetTeleportSetting`, client-side, kept across the session's teleports). The MENU skips that sheet and tells its own server `paydaySeen`, so it is stored as seen there. A show, never a pay. | `Payday.luau:621` (helpers), `:814` (close), `:852` (offer) |
| c. Golf course in a live MENU | `_setOpen` never builds where `hostsFloor()` is false: no 257 parts or movers behind a teleporting menu. `whenFloor` opens it when a local run starts (if that phase opens it). Studio is unchanged (it hosts the floor). | `server/Services/Golf.luau:98`, `:197`, `:1295` |
| d. City view on LOW EFFECTS | LOW builds no fourth layer (`layer4`) and no moving traffic. The ring stays: it hides the ground's edge. Parked cars (static) also stay. Switching LOW mid-session drops or rebuilds them. `BS_CityView.BSLow` says which. | `client/CityView.client.luau:307`, `:383`, `:477` |
| e. Putt's seat guard | Returns before walking the seats when nobody is putting and no seat of its own is still disabled (`self.guarded`, pruned on removal). | `server/Services/Putt.luau:184`, `:199` |
| f. One prompt switch | New `client/UI/PromptGate.luau`: `hold(key)` / `release(key, delay?)`. Prompts are on while no key is held, and nothing is "restored", so out-of-order closes can't leave them off. Owners: the menu (`Menu.luau:4876`, it was a fourth owner), THE SHOWROOM (`Showroom.client:290`), vending (`VendingPanel.luau:483`) and the paycheck (`Payday.luau:735`). | |
| g. Dev loan in the bag | `_returnTool` also takes a loan out of the BAG (only a copy carrying `BSLoan`; an owned one is never touched). A respawn returns every tool loan before forgetting it (deferred past Inventory's own respawn). | `server/Dev/Tester.luau:122`, `:244` |
| h. Dead `cat_tail` | 131236055012882 is gone ("The asset id is invalid"). It is now Roblox's own Grey Cat Tail, 170892848, a Waist piece (ConfigLate2 overrides `NPC_LOOK.ITEMS`; NpcFactory's default matches). Used by THE TAIL prank (`Pranks:tail`, COSTUME `CAT_TAIL`). A piece that fails to load never breaks the outfit: `applyCostume` puts the old description back. | `ConfigLate2.luau:34`, `NpcFactory.luau:242` |

**Tests:**
- Tester "seat guard": with nobody putting, the tick doesn't walk the seat list, and `guarded` is empty after the seat is given back.
- Tester `PRELIVE 7`: a bagged loan goes on END LOAN, and an owned bagged copy stays.
- Pranks' tail tests already check the description by id, so they now check the new tail.

**Verify in Studio:**
- **(a)** Hold the paycheck open at run end in GAME: the lift card should show over it.
- **(b)** Close the paycheck in GAME: the MENU should not show it again.
- **(d)** Turn on SETTINGS → LOW EFFECTS: the far blocks and the cars should go. Turn it off: they come back.
- **(f)** Open the showroom card, let a paycheck come up, close both in either order: prompts should come back.
- **(g)** TESTER-loan a tool with a full hotbar (it goes to the bag), then END LOAN: it should be gone from the bag.
- **(h)** PLAYTEST → the tail prank: a grey tail should be on her back.
- Mummy wrap with the tail on: StuntsFlex leaves its hip stack off while any Waist piece is worn, so a tailed player's mummy wrap has no hip stack. Cosmetic only.

---

## Files changed
- **Server:**
  - `Services/Save.luau`, `Retention.luau`, `Passes.luau`, `DevGate.luau`, `DevPanel.luau`;
  - `Services/Chase.luau`, `SetPiecesMemes.luau`, `Party.luau`, `MoneyMoments.luau`;
  - `Services/Golf.luau`, `Putt.luau`, `NpcFactory.luau`;
  - `Main.server.luau`, `Dev/Tester.luau`.
- **Client:**
  - `MoneyMoments.client`, `OfficeGames.client`, `Purchases.client`, `Showroom.client`, `CityView.client`;
  - `UI/Terminal`, `UI/Payday`, `UI/Menu`, `UI/VendingPanel`;
  - **new** `UI/PromptGate`.
- **Shared:** `PlaceRole.luau`, `ConfigLate2.luau`.
- **Tests:** SaveSafety, DevPanel, OfficeComedy, Matchmaking, Purchases, Tester.

**Run in Studio:** SaveSafety, DevPanel, OfficeComedy, Matchmaking, Purchases, Tester, Pranks, Golf, Putt, CityView, then the full suite.
