# START HERE — 2026-10-12 (for a fresh chat)

STONK STREET (internal BrokeStreet): a Roblox co-op trading game. Owner: Andrew. Report to her in the first person, short and plain.
Read next: docs/notes/HANDOFF_2026-10-10.md (sections 6b–7 cover 10-10 to 10-12), then docs/notes/LIVE_BUG_2026-10-11.md and docs/notes/FAULT_HUNT_2026-10-11.md as needed.

## State on 10-12
- She PUBLISHED once (the 10-11 build, before the fixes). The fixes since are NOT live: the save-lock kick fix, the tutorial/menu fixes, lobby persistence and the phone layout. **She must publish to BOTH places together** (MENU 75778569375588 and GAME 131847111382039).
- The place was saved with all models and perf trims (checked 10-12: gasket, ART_SNAP_Top, lobster, Furnishings CanCollide 467, ScreenOrientation LandscapeSensor).
- Tests on 10-12: Hotbar, Terminal, Matchmaking, Retention, Tutorial, Config, LobbyReturn, FaultHunt all pass (71/71). The last full suite (10-11 night) was 419/421: one test bug fixed, one Spectacle flake.

## What changed on 10-12
- The menu opens on PLAY, or on LOBBY when the player is in one; leaving a lobby goes to PLAY (MenuController :361, Menu :2683).
- Lobby survives a run (Party.luau; ConfigLate PARTY.RETURN_*; suite LobbyReturn): the same members, host, difficulty, visibility and code come back after a run. Needs a LIVE two-place test with 2–3 accounts (checklist in HANDOFF §7).
- Phones: root cause of the "condensed" menu was IgnoreGuiInset (DeviceSafeInsets) plus our own notch maths, so the notch was counted twice. Phone guis now use ScreenInsets.None (Screen.screenSpace / fitRoot / guiInsetX / jumpRect). The menu fills the width, the hotbar is always big (54 px keys), and the in-game phone is the GTA pull-up handset again (HANDOFF §8). Sheet: docs/mockups/phone_edges/sheet.png. Desktop and iPad unchanged.

## Rules learned the hard way (also in memory)
- Never upload tobacco/alcohol/drug/weapon images (a cigar icon got her account moderated 10-11).
- Studio is read-only against live data (Save, lobby registry, badges, return records) unless Workspace.BS_StudioWritesLive.
- screen_capture with camera_position leaves the Edit camera moved: reset it. The Studio game view often doesn't render; use GuiDump + tools/loggrab.py + tools/guirender.py.
- Use fresh subagents for big chunks; only one agent drives Studio at a time.

## Open
- Her look and yes: the GTA pull-up phone (HANDOFF §8, not yet run in Studio), the phone layouts, the save card, the tutorial cards, the white speech bubble, "Days / Earned" on the career card.
- 10-12 night, CODE ONLY, NOT RUN (Studio was closed). FIRST THING in Studio: run these and GuiDump them.
  - Phone layout A: hotbar bottom-left + GTA pull-up phone (HANDOFF §8).
  - JOIN BY CODE height, REDEEM text colour (§9).
  - Spectacle flake setup, ShotFraming wall floor (§10).
  - Suites: Hotbar, Hoop, Spectacle, Monetization, Stunts; ideally a full run.
- Small items left: the phone open/close animation is unwatched.
- Waiting on her: Robux and badge ids plus pictures, the store icon and thumbnails, the Maturity questionnaire, a real playtest with friends; decisions on Personal Stake / perks / Obnoxious Watch slot.
- New models needed later (when uploads feel safe): the chocolate humidor and the cider ice bucket (her uploads didn't take the recolour); hotbar icons still pending upload (crisps, cheque, phone, the snacks, the bag sack).
