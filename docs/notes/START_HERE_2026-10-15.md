# START HERE — 2026-10-15 (for a fresh chat)

STONK STREET (internal BrokeStreet): a Roblox co-op trading game. Owner: Andrew. Report to her in the first person, short and plain.
Read next: docs/notes/HANDOFF_2026-10-10.md §8 to the end (10-12 → 10-15), docs/notes/MOBILE_HUD_BRIEF_2026-10-14.md, docs/notes/PLACEHOLDERS_2026-10-14.md.

## State on 10-15
- **Nothing since the 10-11 publish is live.** Everything below is in Studio only. **Publish to BOTH places together** (MENU 75778569375588 and GAME 131847111382039), but only after the publish hold lifts (more events + the Robux shop, which waits on her product/badge ids).
- **Last full suite: 10-18 after the performance pass (HANDOFF §26): 536 passed, 1 failed, 2 skipped (539).** The failure, OfficeGames/case found, is a walk timeout late in the long run; it passed alone right after (OfficeGames 25/25). The skips are Golf 23 (needs a second client) and the UiCorners tutorial test (Studio was not drawing).
- **Performance pass, 10-18** (docs/notes/PERF_2026-10-18.md, HANDOFF §26): the golf course's movers were the biggest client cost (moved every frame on every client, wherever the camera was). Now culled by view and batched; the HUD, the wall TV bob, PoseTag, ShotMeter and the music volume no longer rewrite unchanged values. Client Lua idle 59 → 39 ms/s (17 with the course out of view), golfing 72 → 47. Verdict: within a phone budget. Her Edit-side to-dos (recommendations only): PropLibrary/GLF_ CollisionFidelity → Box, check Lighting.Technology.

## Built 10-12 → 10-15 (all in Studio)
- **ONE HUD everywhere** (she likes the mobile design "WAY better"):
  - HudZones and HudQueue: one pop-up at a time, flavour goes to the phone with a badge;
  - a slim centred top strip and a Heat chip;
  - the DAY start = a boxless title card; events and calls = light-glass phone-push cards;
  - the phone put away at 55% (× the desktop scale);
  - the hotbar bottom-left everywhere;
  - desktop scale 1.6 (she confirmed);
  - while the terminal is open the HUD steps aside and cut-ins become a line in its header;
  - every canvas is pinned by its centre.
  Rollback: `Config.MOBILE_HUD.DESKTOP = false`.
- **Phone terminal:** the MARKETS list shows at least 2.5 rows (her rule: lists must show they scroll), and the header sits under Roblox's buttons.
- **Basketball v2:** hold/release meter with a green window; auto-aim; the server rolls make/miss; scripted arc; the ball returns to you. The hoop sounds are silent slots waiting for her clips.
- **Teleport speed:** the host's 6 s hold is gone, saves hand off in parallel, the loading-screen minimum is cut after a teleport, and a save-lock race is closed. `[Party:timing]` log lines carry timestamps.
- **Placeholders:**
  - Slickback = real catalogue hair (`Config.SLICKBACK_HAIR_ID`); Shades = the Blender wayfarer;
  - the hotbar uses 3D pictures only;
  - now on real meshes: the second monitor, the corner desk's keyboard and phone, the Entourage shades, the Burn cash, the bought snack, the shredded doc, the Money Gun and the Brick Phone;
  - fixed the EZ crown, which had never shown its mesh.
- **Two new events (MemeTrades): DIAMOND HANDS and BUY THE DIP** (docs/notes/EVENTS_2026-10-15.md). She hasn't seen them yet.

## Open
- **THE TESTER (owner-only), verified 10-18** (docs/notes/TESTER_2026-10-18.md, HANDOFF §24). To open it, press F2 or click the DEV chip, then go to the TESTER tab (second on the rail) or PLAYTEST "12 · GOLF & TOYS".
  - TRY ON / TAKE OFF works for every cosmetic: a loan only, never saved or owned, with a LOAN chip.
  - THE GREEN, NOW, the golf shortcuts, the hoop and the QUALITY ASSURANCE corner by the vending machine all work. A loaned green and DEV rounds pay no luck and never reach the board.
  - Fixed on the way: desk cosmetics never appeared at the 4 trader desks (the Wardrobe bound the chairs before ChairService made their seats).
  - Still to check: a live public server with a second account (needs the publish).
- **Rounded corners, 10-18** (HANDOFF §23): the square block at the put-away phone's top-left is fixed (the peek strip had no corner, and a clip is a rectangle), and so is the desk shop banner's tape. New `Shared.CornerLint` + suite `UiCorners` (every gui, every state, four sizes: 0 offenders) and a Studio watchdog that warns `[CornerLint]` in Output. Use `Theme.cornerFill` / `Theme.innerCorner` for fills inside rounded boxes. Re-run `UiCorners/the tutorial's cards` with Studio's window up (it skipped: Studio was not drawing).
- **SAVE THE PLACE first** (Edit, File > Save to Roblox). Blender batch 19 (10-17, HANDOFF §22) put 13 new models in PropLibrary and replaced GLF_Putter; they exist only in her open Studio until she saves. (The 19 GLF_ golf models from §21 were saved.)
- **Batch 19 + events round 2, 10-17** (HANDOFF §22): the last visible placeholders are meshes, measured in Play where each is used (the only Parts placeholder left is the EZ crown on wide heads). The putter is right-handed now: its insert faces the target. THE PRINTER GOES BRRR, THE TRUST FALL and THE MAIN CHARACTER were fired and fixed (OfficeEvents2 12/12); she has not seen them. Her look: the 60 deg lean onto the knee-high intern, the ribbons, the post, the course set.
- **Mini golf (THE BACK NINE) is built and verified in Studio, 10-17** (HANDOFF §21, sheet `docs/mockups/minigolf/verify_sheet.png`):
  - Her look and feel: a round by hand (mouse, then a phone), the putting animation from a friend's screen, METER.PERIOD 2.2 on a phone, whether par 12 is right, the 9 silent GOLF_* sounds one at a time.
  - Hole 5's chair was softened on 10-17 (slower, a deader knock; §22). Her feel of it is still open.
  - Not run yet: a second client (Golf test 23, a watcher's view of the roll and poses), real input, a clean LIP OUT rest.
- Her look in play: the fades and slides (Studio never animated while hidden), the diamond-glass hands, the paper sheet's size, how the basketball feels, and the two events.
- A real-phone check: the true top bar and the 21 px home bar.
- At 1393x841 the phone's put-away tab covers the bottom 19 px of the desktop DeskShop panel.
- Waiting on her: Robux and badge ids plus pictures, the store icon and thumbnails, the Maturity questionnaire, the hoop sound clips, and a real playtest with friends (lobby return + teleport timing).
- **Asset audit 10-15** (docs/notes/ASSET_AUDIT_2026-10-15.md):
  - Every model the code uses is in the place, and so is every §6 import.
  - Full suite: 447/447.
  - A real run showed 0 Parts placeholders.
  - The 10-14 and 10-15 mesh fixes are now seen working in Play.
- **Ids that don't load:**
  - The elevator music and the typing clip: both already unwired. They need a re-upload under the group.
  - The Rihanna clip: never wire it.
  - Two HELD accessories, which are not wired.
- **Placeholders players can still see** (10-17, after batch 19; the audit has the list):
  - **Worn:** only the EZ crown on wide heads like hers (Parts on purpose until a stretchable crown mesh exists).
  - **Her uploads:** CGR_CigarBox and CHM_IceBucket can't be recoloured by name and need her look.
  - The Lobster waiter was never one in a normal run (NpcFactory's NPC_Waiter), and VERA's sign was removed on 10-04.

## Night of 10-15 → 10-16 (built while she slept)
- **Basketball, three rounds** (HANDOFF §11, §15, §16):
  - played end to end;
  - makes clear the real rim; the rim and board are measured per hoop; a real hop;
  - the real basketball mesh + seams on the held and flying ball (was a plain orange sphere);
  - the ball LEAVES the hand and the hotbar on a shot and comes back to the same slot;
  - new ShotFX make callout in the DAY-title-card style (mock: docs/mockups/hoop_v3/callout_sheet.png);
  - a stronger shake, the net stretches, sparkles, a gold rim glow on PERFECT / deep three;
  - the streak board was black (the screen faced up) and now shows ON A RUN / BEST TODAY / YOU / LAST SHOT.
  - Suites green.
- **Desk putt** (docs/notes/PUTT_2026-10-15.md): the PUTTING_GREEN is playable: the same meter (extracted to UI/ShotMeter.luau), a scripted roll, IN / LIP OUT / SHORT / LONG, 3 tees, a desk streak, a small luck nudge. The green now stays at the desk when its owner stands up. **CODE ONLY, NOT RUN.**
- **Office games** (docs/notes/OFFICE_GAMES_2026-10-15.md, HANDOFF §17): THE JELLY, THE SHAKE, THE CORNER, THE BRIEFCASE. THE CARPET is cut (JumpHeight 0).
  - Verified in Studio and fixed; OfficeGames 25/25.
  - Verdicts: keep all four.
  - Three last small edits are not re-run.
- **NEXT STUDIO SESSION: DONE on 10-16** (HANDOFF §18). Still Studio only; nothing is published.
  - **The putt was played and fixed.**
    - The ball now rolls on the mesh green's real felt: a ramp up to a raised plateau round the cup, where before it went through it.
    - The cup radius and the felt width are now measured properly.
    - The green window now tightens from the back tee (NEAR / FAR_DIST 0.5 / 1.05).
    - Every outcome, the return, the card, the shake, the sparkle, the streak billboard, the luck decay, spam and walking away were checked. Putt 5/5.
  - **The hoop meter is unchanged** after the ShotMeter extraction. Hoop 15/15.
  - **OfficeGames 25/25**, including the three unrun edits.
  - **DeskShop:** the put-away phone now steps aside while the shop is open, as it does for the terminal. Its aside spot is 6 px lower, so the gold rim no longer peeks.
  - **Full suite 482/483.** The one failure was a real Spectacle bug: a group photo could drag a chair to the photo spot. It is fixed, and Spectacle passed 19/19 twice after.
  - **For her:** the putts read 0.4 / 0.7 / 0.9 FT on the mesh green; `PUTT.FT_PER_STUD` about 1.9 would read 0.9 / 1.5 / 2.0. Also feel the putt with a real mouse.
  - **Next:** a real-input playtest (putt + hoop), a second client, a real phone. Then the publish hold as before.

## End of session 10-18 (computer shut down at her request)
- Done 10-18 (HANDOFF §23–§26):
  - rounded-corner leaks fixed + CornerLint and a UiCorners suite;
  - tester area (F2 → TESTER), verified;
  - the meter corners and the ball-cam toggle fixed;
  - the Golf/24 flake fixed;
  - 30 silent sounds filled (review: F2 → PLAYTEST → 4 · SOUND; docs/notes/SOUNDS_2026-10-18.md);
  - performance pass (docs/notes/PERF_2026-10-18.md): client Lua idle 59 → 39 ms/s, golf 72 → 47; verdict: within the phone budget.
- She saved the place after the meter / ball-cam fixes. The sound and perf passes changed code only (it's on disk; resync on the next open). Nothing is published.
- Next: her ear on the sounds; her eye on the fades, golf and events in play; a real phone; a second-client test; the Robux / badge ids; then publish BOTH places together.
- Her Edit-side recommendations (PERF_2026-10-18): CollisionFidelity Box on the PropLibrary/GLF templates, and check Lighting.Technology.
