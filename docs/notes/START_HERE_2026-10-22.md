# START HERE — 2026-10-22 (for a fresh chat)

STONK STREET (internal ids BrokeStreet) is a Roblox co-op trading game. The owner is Andrew. Report to her in the first person, short and plain.

Read next: `docs/notes/HANDOFF_2026-10-10.md` §27–§35 (10-21 → 10-23). **§35 is the latest** (the re-import and the final runs). The pre-live pass is in `docs/notes/PRELIVE_FIXES_2026-10-22.md`. The detail docs are `docs/notes/GAMEPLAY_FIXES_2026-10-21.md`, `docs/notes/MINIGOLF_V2_2026-10-21.md` and `docs/notes/WORLD_2026-10-21.md`.

## State on 10-22
- **Live:** what she published after 10-18. She played it on her phone, which is where the 10-21 lists came from.
- **Studio only (not live):** everything in HANDOFF §27–§32:
  - the real-device UI fixes;
  - the gameplay fixes (vending, auto-bag, deep hoop shots, Chase, the seat guard, THE SHOWROOM, quick match);
  - mini golf v2 (intermission-only, spread round the office, the new meter, the Cash and Robux looks);
  - the city view and the bathroom gags;
  - the 10-22 fixes;
  - the pre-live fixes (§32): buys refused in the teleport window, the owner-only dev panel, the fallback floor (`BS_FloorLive`), PromptGate, and the rest.
- **The place is NOT saved.** On 10-23 the World21 props had survived. The paper toss models (PTB_Bin, PTP_Ball, PTM_Memos, from Model 94333259308035) were re-imported (§35) and exist only in her open Studio until she saves.
- **10-22 verification (§31):** every area was played and measured in Studio.
  - Suites green, apart from one known flake (Spectacle "real bodies", below).
  - Full suite: 572 / 581 passed, 1 skip. All 8 failures were then explained or fixed.
  - The console shows no errors.
- **§32 verified (10-22, in Studio):**
  - All 14 named suites are green.
  - Every hand check passed: the showroom buy mid-handoff, the splash with no halftone, rank 254 refused, Ted's chase with `navBuilds = 1`, money moments, the fake local launch, PromptGate in mixed order, LOW EFFECTS, and the cat tail.
  - One fix: `client/UI/Payday.luau:621` and `:756`. A showroom or vending card closed under the paycheck no longer comes back as a dead card.
  - Full suite: 576 / 585 passed, 2 skips. All 7 failures passed when re-run alone (4 were UiCorners, failing only because Studio was not drawing).
- **§33 (10-22/23), flake hardening:**
  - Full suite: **603 / 604 passed, 0 failed, 1 skip (Golf 23)**, PaperToss included.
  - The second run was interrupted when Studio closed.
- **§35 (10-23), the re-import and the final runs:**
  - Paper toss imported (MISSED 0), and every hand check passed: the note's facing, the fan's spin axis, the cabinet height, the bins clear of the map, a held PERFECT back to the same slot, the bell mid-flight.
  - Real fix: luck from a memo landing at the bell is now paid at that bell (`Services/PaperToss.luau:628`).
  - Full runs: #1 **604/605 green**, #2 603 (1 vend-stick flake, fixed), #3 **604/605 green**, #4 603 (the mentor's arm in the easel, fixed). After the fixes, Memes + WorldLooks + Bodies + PaperToss were 50/50.
  - The console's one error is new: the liquidation oof (`roblox-death`, 73199459117899) is "not approved for the requester". It needs a re-upload.
- **Sync:** Rojo is live; the fallback is `tools/syncserve.py` (port 8777) plus the `tools/resync.luau` body in Edit.
- **Config:** new blocks go in `src/shared/ConfigLate2.luau`, before its final `end`. ConfigLate is 194 KB, close to Studio's 200 KB limit.

## What she must do
1. **The WIN halftone:** re-upload the PNG under the group (the old id 104439319075808 is hers, not the group's, so it drew blank live). Paste the new IMAGE id into `Config.WIN_HALFTONE_IMAGE` in `src/shared/ConfigLate2.luau`. Until then the win splash shows just the numbers, with no burst.
2. **Save the place** (File > Save to Roblox).
3. **Publish BOTH places together**: MENU 75778569375588 and GAME 131847111382039. One file goes to both. Nothing from §27 onward is live until she does.
4. **Ids:**
   - PROD_SNACK (the vending Robux row reads NOT YET until then);
   - PASS_COURSE (THE CORNER OFFICE COURSE PASS, 39 R$; the paste line is in MINIGOLF_V2 §5);
   - the other Robux and badge ids.
5. **The liquidation oof:** re-upload an oof under the group (or pick another clip) and replace id 73199459117899 (`roblox-death`, `ConfigLate.luau:494`). Roblox now refuses that id, so the liquidation drop is silent.
6. **Her ear:** the 7 bathroom sounds and their alternates (F2 → PLAYTEST → 4 · SOUND, rows `BATHROOM_<KEY> · option A/B/C`). All of them load.
7. **Her eye, on a phone:**
   - the strip, the DAY card and the backdrops (§27);
   - the city view out of the window;
   - THE SHOWROOM close-up (and whether G is the right key);
   - the glass toasts from the hoop and the hotbar;
   - golf between days (the bell parks the ball; it comes back at DEBRIEF).
   - Also: CGR_CigarBox and CHM_IceBucket still can't be recoloured by name.

## Open list
- **Flakes: fixed (HANDOFF §33).**
  - The causes:
    - a test helper dragged TraderStation_4's chair 23 studs;
    - a paycheck covered newly added guis;
    - tweens freeze in a hidden Studio.
  - 10-23 (§35): four full runs. Two were fully green (604/605, the 1 skip being Golf 23), and the other two each had one new one-off flake, now fixed: the vend stick in Bodies' crawl test, and the mentor's arm in the easel. The two consecutive all-green runs with every fix loaded are still not achieved; one more pair would close it.
  - Bodies' liquidation drag failed once when run alone. The drag now logs why it ended (`ended`), so if it fails again, read the test's failure line.
- **Esc on desktop** opens Roblox's menu and does not close the showroom card or the vending panel (CAS can't take Esc from Roblox). CLOSE, E or walking away all work.
- **Avatar Joint Upgrade:** her body's joints are AnimationConstraints. The cigar bite is fixed (Transform on PreSimulation). Other client code that tweens a Motor6D's C0 on a player's body may silently do nothing; worth a sweep.
- **CameraBounds** pulls every camera, scripted shots included. THE SHOWROOM opts out with the `BSNoBounds` camera attribute. Other beats that set CFrame before CameraBounds' render step could hit the same thing.
- **Verify live after the publish:** a group admin's F2 does nothing, and hers opens the panel. Also force a ReserveServer failure in the MENU: the local run should have vending BROWSE, THE SHOWROOM, the bell and the office games.
- **Paper toss §11, not run yet:** the phone at 844x390, a chair with a memo in hand, the two looks, a second client.
- **Not run yet:**
  - a second client (Golf 23; the watcher's view of the golf roll, trail and looks);
  - a real phone;
  - a live server with a second account (THE TESTER, quick match across servers).
- **Perf:** the city view, measured on a phone with the window in and out of sight (WORLD §4.5).

## Rules that bit this pass (keep)
- **The Studio MCP restores the camera when an `execute_luau` call returns.** Open camera beats with a key press (`user_keyboard_input`) and read the camera in a later call.
- **Studio stops drawing a few seconds after the last input,** even in front. Tweens and prompts stall and UiCorners fails. Press F15 (unused) to wake it, and keep pressing it during long runs. Real screenshots: PowerShell `CopyFromScreen`.
- **A respawn clears Folders in PlayerGui.** Anything parented there must be remade (PromptStyle now does this).
- **Never** upload anything, never set `Workspace.BS_StudioWritesLive`, and never save her place for her.
- Parse-check with `stylua --syntax luau - < FILE > /dev/null`; never let stylua rewrite files.
