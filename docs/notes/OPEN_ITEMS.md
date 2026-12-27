# OPEN ITEMS — the one list (audited 2026-10-04)

This is the authoritative list of what is still open in STONK STREET. It was
built by reading every docs/notes/ISSUES.md entry from 2026-09-27 to 2026-10-04, the
`## Open` section, and the handoff, monetization, plan, fixes, sounds, icon and
naming docs. Each candidate was then checked against `src/` (or a later
ISSUES entry). If something looks open in an old note but is not listed in A-D,
check section E before redoing it.

**Being worked on right now, by other workers.** These items are still listed
below, marked **(in progress)**:
- the character keeps the run animation after the bell (B1)
- section C, the Blender props
- section D's light show for the entourage and followers, and the shady
  tickers (D1-D4)

Every line gives: the item · where it is (a file, or an ISSUES entry by date) ·
**how to finish** it.
Paths are relative to `src/` unless they say otherwise.

---

## A. NEEDS THE OWNER (decisions, ids, uploads, checks only eyes can do)

### Ids and uploads
1. **Robux ids.** Every row in `Config.ROBUX` still has `id = 0`. Every row delivers now: BUNDLE_SIGNING_BONUS, PROD_SNACK, PROD_ROUND, PASS_CHANT (2026-10-03), and PASS_FLOOR_BOSS, PASS_WARDROBE, PASS_GOLD_FLEX, PASS_LOADOUT (2026-10-04, lane L3a). Note `docs/notes/MONETIZATION_SETUP.md` §4: with all six pass ids in, cosmetic ownership turns on by itself. · `shared/Config.luau` 1728-1766, `docs/notes/MONETIZATION_SETUP.md` §1/§3. · **Finish:** create them on the Creator Dashboard, then paste the ids as one appended `Config.robuxBySku("<SKU>").id = …` block. Optionally run `tools/create_products.py --create` (it has never been run). Then do one test purchase in Studio.
2. **DONE 2026-10-04 (L3a):** PASS_FLOOR_BOSS, PASS_WARDROBE, PASS_GOLD_FLEX and PASS_LOADOUT are built and deliver; create them with the descriptions in `docs/notes/MONETIZATION_SETUP.md` §2 (three descriptions were edited to match the build — check them).
3. **Pass prices and the Cash tier.** The R$ prices are placeholders. Open questions: does the Cash tier keep its prices once ownership is enforced, and does the cigar stay free? · `docs/notes/MONETIZATION_PROPOSAL.md` §6, §4. · **Finish:** her answer, then edit Config.
4. **elevator-music and typing do not load.** AssetFetchStatus is Failure for ids 127318813311835 and 72465535925123. · ISSUES 2026-10-04 "the sounds go in", `Config.SOUND_BANK`. · **Finish:** re-upload both as group-owned (or grant them to the experience). Then set `SOUND_USE.ELEVATOR_RIDE = "elevator-music"` and `SOUND_USE.FACEPLATE_TYPING = "typing"`, and re-check with PreloadAsync and TimeLength > 0.
5. **rihanna-rude-boy does not load, and it is a commercial song.** · `SOUND_BANK["rihanna-rude-boy"]`. · **Finish:** say whether to drop it from the bank. Recommendation: drop it.
6. **Three soundboard sounds are unidentified:** `ding` (84029369331469), `censored-name` (95095657357688), `pvz-newspaper` (126876503805492). Each has `where = "???"`. · Config 3476-3479. · **Finish:** she says what each one is and what moment it is for, then wire it in `SOUND_USE`. (audiojoiner was identified on 2026-10-04: it is a cash register, now on THE MONEY BELT's last stack.)
7. **Sound slots still silent (id 0):** BOSS_MUSIC (loops while the boss bar is up), BGM (spare), SNAP `THUNDER_ID`, PUMP `HISS_ID`, CHANT `HUM_ID` / `BELL_ID`. THUMP_ID and DRUM_ID are optional; they fall back to the desk thud. · `docs/notes/PROMO_AND_SOUNDS.md` "Silent slots". · **Finish:** she uploads sounds (group-owned), then the ids go in Config and get verified.
8. **Sound timing questions.** All of these were measured, then picked by the worker, and each is one Config number:
   - SNEEZE blast `BODIES.SNEEZE.PEAK` = 0.85 s. Try 1.75 if the ACHOO she hears is the third burst.
   - Liquidation `SCRATCH_LEAD` 0.45 s: a beat of freeze before BULLET TIME. 0 overlaps them.
   - chest-thump plays ONCE per chant (the 14.8 s clip), not per beat.
   - crowd-laughter plays three times, at 0 / 3.2 / 7.0 s.
   - drumroll is trimmed to 3.4-8.9 s.
   - The desk phone rings twice, then waits `RING_PAUSE` 1.6 s.
   - The mog-song walk-ups: MANGO, GLOW UP, SNAP.
   - `HR_STICKER = "what-a-good-boy"` is marked **PROPOSED**: yes or no?
   - `AUDIO_GAIN` 1.3 ("make everything a bit louder"): is it right?

   · ISSUES 2026-10-04, `docs/notes/PROMO_AND_SOUNDS.md` "Wired sounds". · **Finish:** she plays each one from the dev panel's NEW → SOUNDBOARD and says keep or change.
9. **Verity's pronoun.** DONE 2026-10-06 (OCT6 OWNER): **he/him** — the owner's call; the ARG gives no gender (Know Your Meme calls the AI "it"; the fandom's "He belongs to backrooms" meme says "he"). The two Floor Desk headlines now read HE/HIS; player copy elsewhere is first-person. Was: The copy and the code comments call her "she/her". The owner's note on the ball said "he's walking around". She also renamed VERA to VERITY and had the sign removed (Config tail, 2026-10-04). · `shared/Config.luau` 3574-3579, `client/UI/Vera.luau` ("VERITY · ASSISTANT"). · **Finish:** she picks she / he / it. Then make the copy and the comments match.
10. **38 shop icons, the game icon and the thumbnails.** All are procedural placeholders today. · `docs/notes/ICON_BRIEF.md`, `docs/notes/NAMING_AND_THUMBNAILS.md` Part 2. · **Finish:** she generates them and uploads them through Asset Manager with the group place open (images uploaded from a personal account do not render). Then put the ids in.
11. **Real clothing for the suits.** Suits are BodyColors plus a lapel piece. The Robux "four suits" pass (built 2026-10-04 the same way) wants them too: eight Shirt/Pants pairs in all. · ISSUES 2026-09-28 "Cosmetics actually go on". · **Finish:** she uploads clothing (group-owned) or picks catalog ids.
12. **Publish (on hold).** Hold until more events and the Robux shop are done. Then she publishes the ONE Broke Street file to both places (PlaceRole picks MENU / GAME), and renames the places on the Dashboard to STONK STREET. · `docs/notes/HANDOFF_WHATS_LEFT.md` §2.2, `docs/notes/PUBLISH_SECOND_PLACE.md`. · **Finish:** her click. Do not publish for her.
13. **Checks that can only happen after publishing.** · HANDOFF_WHATS_LEFT §3, ISSUES 2026-09-29 (evening). · **Finish:** run these on a live server:
    - Matchmaking round trip: dev panel MATCHMAKING → SELF-TEST, then a real two-player launch.
    - Dev-panel authorisation with a non-dev alt account.
    - A real Robux receipt.

### Decisions nobody has made
14. **Trend phases.** PHASE_MIN 45 / PHASE_MAX 110 s. The question: "do the charts look like long straight ramps?" · HANDOFF_WHATS_LEFT §8. · **Finish:** if she says yes, halve both.
15. **The six clean desk-shop items** (locked today). The proposal: keep and wire EXTRA_SLOT, INDICATORS, COFFEE and a rescoped SECOND_MONITOR; cut BIG_STEPS and FAST_EXEC. · MONETIZATION_PROPOSAL §3.1. · **Finish:** her keep/cut, then the D15 build.
16. **Liquidation overshoot.** The bar stops at 90%, but a liquidation can take up to 150% of the stake, and the extra comes out of the shared Bank. Measured: 103% taken. · ISSUES 2026-09-27 "Volatility and leverage". · **Finish:** her call. Keep the overshoot and name it on the splash (B-code), or remove it.
17. **Leaderboards tie at the day cap.** At the cap the board becomes a pure bank ranking. · ISSUES 2026-09-27 run lane. · **Finish:** decide whether to add a "won" flag (D11).
18. **The bull has no name** on its plaque. · `client/Interact.client.luau` buildBullPlaque. · **Finish:** she names it, then add one line to the plaque.
19. **The fourth toilet has no stall** (`BTH_BathroomSet`, x 31.37, z 15.90). · ISSUES 2026-09-27. · **Finish:** a stall or delete it (Studio geometry).
20. **Small old calls, all reversible:**
    - The lobster waiter's tip debits the Bank. Setting `TIP_FRACTION = 0` removes it.
    - The CHEST THUMP rides HOT_HAND at any time of day, not "at lunch".
    - The FLOOR BOSS typed nameplate: is it worth its moderation surface? (Built 2026-10-04 the safe way: TextService filter before storing and on every display, never raw on failure, 20 chars, rate-limited. Her yes/no still stands; "no" = drop the panel and the desk shows the DisplayName.)
    - "Wolf feels bigger": is the difficulty spread enough now?

    · ISSUES 2026-09-29, 2026-10-03 lane B, MONETIZATION_PROPOSAL §6. · **Finish:** her yes/no on each.

### Eyes-only playtest checks (measured, never seen: `screen_capture` does not work)
21. **GRR MONDAYS white-out:** on a body (including layered or PBR clothing), on the TV card, and the FACEPLATE post. Also the bottle rolling under a desk on a crowded floor. · ISSUES 2026-10-04 P1.
22. **Camera beats:** BULLET TIME's orbit, the ASSEMBLE orbit around the real bodies, the photo's lens cut and flash, the elevator hold, the restored angle after the lift, the tutorial film's framing. · ISSUES 2026-10-03 W3, 2026-10-04 P3, 2026-10-01.
23. **Bodies:**
    - the limp fire-drill carry, the ankle drag, the crawl, the sneeze wind-up and desk flip
    - a real banana-peel walk-over in a client (the test only put the player ON the peel)
    - **the poses the integration pass made visible for the first time:** the followers, party girls, snap interns, fan intern, belt intern, gym bro, the firefighter's hands, HR's arms, the pen arm, the bowl intern

    · ISSUES 2026-10-03 integration, 2026-10-04 P3.
24. **Verity:** the ball's face and its wrong face, and his chat bubble on arrival (CoreGui cannot be read). · ISSUES 2026-10-03 W1, 2026-10-04 P3.
25. **Stunts:** the suits on other avatars, the storm cloud and lightning flicker, the plank, the mummy, R6 bodies, two stunts at once, the fire through the glass, a 2+ player photo or assemble shot. · ISSUES 2026-10-03 D1/D2.
26. **UI:**
    - the boss bar against an event banner (see B2)
    - the GG card on the terminal chart
    - the REPLY ALL toast
    - the phone buzz and texts from A

    · ISSUES 2026-10-03 lane B / W2.
27. **Pacing:** does the EventDirector feel like "events at the best times" across a real 7-day run? · ISSUES 2026-10-04 P2.
28. **Audio in the GAME place:** the floor music, and its fade at settlement (Studio boots as MENU, so neither was heard). · ISSUES 2026-10-04 sounds.
29. **Old feel checks:**
    - chair drive lag with real network ownership, drag-to-spin gain, whether left mouse is the right button
    - the desk monitors at PPS 150
    - the floor rendering glitch (the carpet z-fight was fixed; anything left is something else)

    · ISSUES 2026-09-27 lane C.

---

## B. CODE-FIXABLE NOW

### Bugs and layout
1. **(in progress)** The character keeps the run animation after the bell. · another worker. · **Finish:** their entry in docs/notes/ISSUES.md.
2. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** ~~The boss bar covers the bottom of an event banner.~~ The BossBar sits at `fromScale(0.5, 0.252)`, 0.13 tall. The banner is at EVENT_Y 234 on Alerts' 900-tall canvas (≈ 0.26 down) and is 124+ tall, so the two overlap whenever both are up. · `client/UI/BossBar.luau:53`, `client/UI/Alerts.luau:283-332`. · **Finish:** while a banner is visible, push the bar below it (or dock the bar above the terminal at the bottom). Measure both AbsolutePositions in the Client at 1393x841.
3. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** ~~The REPLY ALL toast is hidden under the dev panel.~~ The toast ScreenGui has order 23; the panel has 200. Studio and dev only. · `client/OfficeComedy.client.luau:209`. · **Finish:** raise the toast above 200 while the panel is open, or accept it as dev-only (write that down).
4. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** (the LIVE card, arrest strip and slam are Scale; banner/toast/card stay offset, reason in ISSUES) ~~The LIVE news card is sized in pixels:~~ `fromOffset(NEWS_W, NEWS_H)`, a 52x22 badge, offset positions. The rest of Alerts (banner, toast, card) is offset too. · `client/UI/Alerts.luau:1088-1097`. · **Finish:** convert the LIVE card to Scale on the canvas (the owner's rule), then re-measure: nothing under 14 px, nothing overlapping.
5. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** ~~15 px GothamSSm Regular in the phone has a space narrower than its letter gaps.~~ It is the same root cause as "whoisthis". · `client/UI/Phone.luau:596, 724, 801, 1218` (`Theme.FACE.BODY`, 15). · **Finish:** switch to GothamSSm Medium at 16, as Faceplate did. Re-measure TextFits for every row.
6. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **Verity's ball can land on a monitor or pass through a desk mid-hop.** `_ground` takes whatever the ray hits first, and nothing checks the arc for clearance. · `server/Services/MechanicsVera.luau` `_wanderHop` / `_toward` / `_ground` (≈280-400). · **Finish:** land only on the floor or a `DSK_Top`, spherecast along the hop arc, and drop or turn any hop that hits a part. Add a Mechanics test: 200 hops, 0 landings on CRT/KBD parts, 0 arc intersections.
7. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **The ASSEMBLE orbit (up to ~15.35 studs) can clip walls and desks,** and CameraBounds does not pull in a Scriptable shot. · `client/Spectacle.client.luau:103-135`. · **Finish:** raycast from the group centre to the camera each frame against the map shell and furniture, and shorten the radius to just inside the hit.
8. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **The GLOW UP shades float in front of long snouts or Face accessories.** · `shared/HeadFit.luau` `shades` (≈270-290). · **Finish:** clamp the lens plane to at most ~0.25 in front of the eye line. Test it with the existing stand-in "furry" head plus a long Face accessory.
9. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **The firefighter helmets are still sized from `head.Size`.** · `server/Services/OfficeDrills.luau:485` (FIR_Helmet), `server/Services/StuntsSpectacle.luau:239` (FF_Helmet). · **Finish:** fit them with HeadFit (measured crown and outline, like the EZ crown). Assert the gap is ≤ 0.05 in the OfficeDrills test.
10. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **Flaky test: Memes "the cuffs go on…".** The officer never arrives. It passes alone. · `server/Dev/Tests/Memes.luau`, `SetPiecesMemes` cuffs. · **Finish:** log the officer's route and stops on failure. It is likely a blocked path or a leftover actor from the previous test, so clear the target's surroundings or give the walk a re-plan.
11. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **Flaky test: Bodies "the sneeze flips the desk".** TRC_Bin moved < 1 stud. It passes alone. · `server/Dev/Tests/Bodies.luau`, `Bodies:_flipDesk`. · **Finish:** find out whether a previous test (a chimp knock, an intern swarm) already moved the bin. Reset or measure from the bin's position at flip time, not its home.
12. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **The THINGS TO SAY mentor's facing scores 0.76 against a 0.7 bar.** It passes, but only just. · `server/Services/SetPiecesMemes.luau` ≈718, test `Memes.luau:336`. · **Finish:** face him at the interns' centroid and raise the bar to 0.9.
13. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **Toilet newspaper pages 2 and 3 are always dashes.** The provider ignores the count it is asked for: the paper asks for 9 and gets 3. · `server/Main.server.luau:767`. · **Finish:** `function(count) return news:recentHeadlines(count) end`.
14. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** ~~The HUD bar under QUOTA shows the clock, not the quota.~~ That was her ask on 2026-09-27. · `client/UI/HUDPanel.luau:770-774`. · **Finish:** fill = bank / quota during TRADING (green once met). Keep the phase fill for SHOP.
15. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **The quota board is the weakest wall surface.** The header and regime line are 8-9 screen px, the values 11. · `client/WallDisplays.client.luau` ≈462-529. · **Finish:** a layout pass with fewer, taller rows. Measure screen px at 30 studs.
16. **DONE (L1b, 2026-10-04 — ISSUES "L1b: the terminal").** ~~The ticker symbol colour wants a `uiColor` on `Config.ASSETS`.~~ Every symbol is amber today. · `client/WallDisplays.client.luau:368`, `client/UI/Terminal.luau` tickerInk. · **Finish:** append `uiColor` to Config (never green or red), then read it in the ticker, the rail and the monitors.
17. **DONE (L1b, 2026-10-04; measured in the Client).** ~~The coffee-run volunteer's terminal does not grey out while away.~~ The server refuses, but the UI does not show it. · Interactables `sendAway`, `client/UI/Terminal.luau`. · **Finish:** send `awayUntil` in the state and disable LONG/SHORT with "GETTING COFFEE · 0:12".
18. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** ~~The bail card is hidden during SHOP.~~ The desk shop covers the HUD. · `client/UI/DeskShop.luau`, HUDPanel `_renderBail`. · **Finish:** show a POST BAIL row in the desk shop while somebody is in custody.
19. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** (withheld news sources get a "?" disc too) ~~The phone's avatar initial uses the username.~~ · `client/UI/Phone.luau:254`. · **Finish:** use the DisplayName for real players; keep NPC callers as they are.
20. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **A player who joins mid-emote does not see it.** · `server/Services/MechanicsEmotes.luau`. · **Finish:** re-send the live drive packet on PlayerAdded.
21. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** (it was already white: rgb 255,255,255; no change) ~~The "A was right/wrong" Alerts toast reportedly shows DIM grey for 2 s~~ (grey text reads as AI work). · ISSUES 2026-10-03 W2, `client/UI/Alerts.luau` toast path. · **Finish:** measure its colour in the Client, and make it white if it is DIM.
22. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** ~~Two RenderStepped connections in MenuController,~~ one re-hiding the character every frame (⚪ perf). · `client/MenuController.client.luau:145, 216`. · **Finish:** fold them into one, and re-hide only on CharacterAdded or DescendantAdded.
23. **DONE (L1b, measured 2026-10-05 — ISSUES "L1b: the terminal"; shop scroller padded; ShopKit desk shop at narrow not re-measured).** ~~Unverified but measurable:~~
    - the GG SAY IT card on the open terminal's chart
    - cosmetic card borders clipped at the menu shop's scroll edges
    - ShopKit and the terminal at a short or narrow window (1366x768, interface scale)

    · ISSUES 2026-10-03 lane B, 2026-09-27 second playtest. · **Finish:** measure each in the Client, and fix what fails (UIPadding on the scroller; a narrow type ramp).
24. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **Bathroom accusation banner:** a colour telegraph landing in the same second can overwrite it (low). · `server/Services/Fortune.luau` `_accuse`. · **Finish:** ask the EventDirector, or queue the accusation behind the banner.
25. **DONE 2026-10-04 (L2, ISSUES "L2: world fixes and flaky tests").** **Stale text.**
    - Config's STUNTS "DELIVERY IS NOT BUILT" paragraph
    - the CAPTION / toner comments in the GRR block
    - HANDOFF_SHOP_WARDROBE §3/§5 and HANDOFF_EVENTS_2 §3/§5
    - the dead `Config.VOLATILITY_SCALE`
    - docs/notes/ISSUES.md has no entry for the 2026-10-04 VERA → VERITY rename, the sign removal, AUDIO_GAIN or the audiojoiner wiring (they are only in Config)

    · **Finish:** write that ISSUES entry, and fix the comments when the files are next touched.

### Content to build: the four Robux passes that cannot be sold — ALL DONE 2026-10-04 (lane L3a, ISSUES "L3a: the four passes deliver")
Size is the rough effort (S / M / L).
26. **DONE (L3a).** **PASS_FLOOR_BOSS (L):** the corner desk (a new station in Studio, plus Wardrobe's desk binding), gold on everything, and a typed nameplate (TextService filter; see A20). · `Config.ROBUX` 1728, `Wardrobe.luau`. · **Finish:** build it, set `DELIVERS.PASS_FLOOR_BOSS = true`, add a Purchases test.
27. **DONE (L3a).** **PASS_WARDROBE (M):** four Robux-only suits, worn like SUIT_NAVY. Real Shirt/Pants depend on A11. · Wardrobe `WORN`. · **Finish:** four `WORN` builders with a Robux-tier ownership check, then flip DELIVERS.
28. **DONE (L3a).** **PASS_GOLD_FLEX (M):** a gold finish on the MGN_MoneyGun mesh (Foil or gold), and the fired notes carry the buyer's face (a headshot on the bill art). · `Interactables.luau` money gun, `client/Interact.client.luau` bills. · **Finish:** gate on the pass, then flip DELIVERS.
29. **DONE (L3a; the switcher is in the menu shop, desc edited to say so).** **PASS_LOADOUT (M):** save three full loadouts and switch between them at the desk. · `Save.luau` (a new `loadouts` field, also added to `_write`'s payload), the menu shop UI. · **Finish:** build it, then flip DELIVERS.
    (PASS_CHANT is built and delivers. It only needs its id: A1.)

---

## C. BLENDER PROPS still built from Parts (or cloned and dyed meshes) — batches 12-14 and 16 done (2026-10-05)

**2026-10-05:** every row 1-37 except the firefighter outfit (8, 9: L2's HeadFit kits; `FIR_HelmetMesh` is imported but not wired) and the interns' phones (20, uses `SPH_Phone` already) now has a Blender mesh — batches 12, 13 (ISSUES "Blender batch 12+") and 14 (ISSUES "Blender batch 14+: the rest", asset 121339334142227, `batch14.py` + `batch15.py`). Each builder looks the mesh up through `shared/PropMesh` and keeps its Parts build as the fallback. Row 38 (the bull's head) is still open. **Batches 14 and 16 live only in the open Studio session until the place is saved.**

**2026-10-05, batch 16** (ISSUES "Blender: the corner desk, the party, the old stunts", asset 77204388447064, `batch16.py`): the Floor Boss corner desk, chair, monitor and lamp (`CornerDesk.dress`); THE LEAVING DO's table, cake and banner; from the list below, the jet cabin, the shopping bag, the lunch cloche, the car cover and bow, the course ring light and the photographer's camera; and seven Wardrobe desk props (DESK_BULL, TROPHY, SUPERCAR, MODEL_YACHT, SAFE, OWN_ICE_BUCKET, FERN). The Parts stay as the fallback and the invisible hosts.

Every one named in ISSUES, de-duplicated. Model or part names are as the code builds them. VERA's sign is gone (the owner had it removed), so it is not listed.

| # | prop | current name(s) | built in |
|---|---|---|---|
| 1 | the mango | `MNG_Mango` | `server/Services/OfficeComedy.luau` |
| 2 | the mango knife | `MNG_Knife` | OfficeComedy |
| 3 | the mango table | `MNG_Table` | OfficeComedy |
| 4 | the teddy bear (18 sphere parts) | `GRR_Bear` | OfficeComedy |
| 5 | the bear's phone | `GRR_Phone` | OfficeComedy |
| 6 | the ink/white-out glob | `GRR_Toner` | OfficeComedy |
| 7 | the WHITE-OUT bottle | `GRR_WhiteOutBottle` | OfficeComedy |
| 8 | the firefighter outfit (turnout coat, helmet, bands) | `FIR_Firefighter` kit, `FIR_Helmet` | `server/Services/OfficeDrills.luau` (`_dressFirefighter`) |
| 9 | THE BURN's fallback helmet | `FF_Helmet` | `server/Services/StuntsSpectacle.luau` |
| 10 | the HR glass room | `HR_GlassRoom` | OfficeDrills |
| 11 | the lift car interior | `ELV_Car` | OfficeDrills |
| 12 | the I WAS HEARD sticker (⚪) | `HR_Sticker` | OfficeDrills |
| 13 | the expired energy drink | `SNK_EnergyDrink` | `server/Services/Bodies.luau` |
| 14 | the sneeze papers (⚪) | `SNZ_Paper` | Bodies |
| 15 | the EZ crown | `MECH_EZCrown` | `server/Services/MechanicsEmotes.luau` / Mechanics |
| 16 | the Verity ball (a sphere with a modelled face) | `MECH_VeraBall` | `server/Services/MechanicsVera.luau` |
| 17 | the storm cloud | `SNP_Cloud` (+`SNP_Rain`, `SNP_Nozzle`) | `server/Services/StuntsFlex.luau` |
| 18 | the snap platform | `SNP_Platform`, `SNP_Column`, `SNP_Ring` | StuntsFlex |
| 19 | the rented-storm sign | `SNP_Sign`, `SNP_SignPole` | StuntsFlex |
| 20 | the interns' phones | `SNP_Phone`, `SNP_PhoneScreen`, `SNP_PhoneRec` | StuntsFlex |
| 21 | the gold lapels | `SNP_GoldLapels` | StuntsFlex |
| 22 | the banknote stacks + tape wrap (money belt) | `BLT_Stack`, `BLT_Wrap`, `BLT_Pile` | StuntsFlex |
| 23 | THE PUMP's ticker board | `PMP_Board`, `PMP_Trim`, `PMP_Wire` | StuntsFlex |
| 24 | the gym bro's terry sweatband | `PMP_Sweatband` (HeadFit.band) | StuntsFlex + `shared/HeadFit.luau` |
| 25 | the forklift | `PIL_Forklift` | `server/Services/Spectacle.luau` |
| 26 | the tripod and camera | `PHO_Tripod` | Spectacle |
| 27 | the gallery gold frame (⚪) | `GAL_Frame` (+`GAL_Back`, `GAL_Face`) | Spectacle |
| 28 | the aerial ladder (bucket, rungs) | `BRN_Ladder` | StuntsSpectacle |
| 29 | the balcony deck and railings | `BRN_Deck` | StuntsSpectacle |
| 30 | the raccoon | `RCN_Raccoon` | `server/Services/SetPiecesMemes.luau` |
| 31 | the pumpkin | `SPK_Pumpkin` | SetPiecesMemes |
| 32 | the flipchart easel and pad (keep the SurfaceGui text) | `TTS_Flipchart` | SetPiecesMemes |
| 33 | the oversized cuffs | `CUF_Cuffs` | SetPiecesMemes |
| 34 | the ghost's sheet (⚪) | `GHO_Drape`, `GHO_Cap`, `GHO_Eye` | SetPiecesMemes |
| 35 | THE EDIT's screen wall (⚪) | `EDT_Frame`, `EDT_Panel` | `server/Services/StuntsMemes.luau` |
| 36 | the sunglasses (round, gold wire) | `GLW_Lens`, `GLW_Frame` (HeadFit.shades) | `shared/HeadFit.luau`, StuntsMemes |
| 37 | the suited chimp (jacket, shirt, tie): cloned and dyed CHM meshes | `CHM_SuitJacket`, `CHM_SuitShirt`, `CHM_SuitSleeves`, `CHM_SuitSleevesIn` | `server/Services/SetPieces.luau` `_chimpSuit` |
| 38 | the bull head reads "a bit rhino" from 3/4 front (⚪, a mesh fix) | `BUL_BullStatue` | `assets/blender/props/bull_statue.py` |

Also built from Parts but never flagged as Blender TODOs. These are lower priority; listed so nobody thinks they are meshes:
- the stunt props in `server/Services/Stunts.luau`: ✅ batch 16 — the jet cabin (`JET_MeshCabin`), the bag (`BAG_MeshBag`), the ring light (`CRS_MeshRingLight`), the car cover and bow (`COV_MeshSheet`, `COV_MeshBow`), the cloche (`LUN_Cloche`), the camera (`DSL_Camera`); `STN_DiscoBall` was already the DSC_DiscoBall mesh. Still Parts: the jet set's JET_Post phone, the course's table / board / tent card, the cover's ribbons
- the 21 Wardrobe cosmetic templates in `server/Services/Wardrobe.luau`: ✅ batch 16 desk props FERN, TROPHY, DESK_BULL, OWN_ICE_BUCKET, MODEL_YACHT, SUPERCAR, SAFE (`WRD_<id>`). Still Parts: WORN SHADES, SLICKBACK, WATCH, THE_ICE, SUSPENDERS, NAMEPLATE_BRASS, SUIT_CREAM (body-fitted); PROPS WATCH_TRAY, GOLD_KEYBOARD, SECOND_PHONE, OWN_HUMIDOR, AWARD_WALL, PUTTING_GREEN. THE_WATCH already uses the WCH_TheWatch mesh.
- the corner desk's keyboard and phone (Parts; older keyboard / desk-phone meshes exist in PropLibrary)

**How to finish each:**
1. Model it in `assets/blender/props/<batch>.py` under the SAME name.
2. Bundle, `python assets/propcolors.py`, `tools/roblox_assets.py upload`.
3. Import into PropLibrary.
4. In the builder, look the model up first and keep the Parts build as the fallback (the `findImported` / `bodyFromModel` pattern).
5. Run the suite that covers it.

---

## D. FEATURES FROM OLDER BRIEFS, still unbuilt

1. **(in progress)** A light show for THE ENTOURAGE and THE FOLLOWERS. · HANDOFF_WHATS_LEFT §6, `Stunts:_lightShow`. · **Finish:** a palette row in `SHOW_COLOURS` + `WASHES`, called from both stunts.
2. **(in progress)** Shady tickers: the rail sparkline lies a little. · HANDOFF_WHATS_LEFT §7, `client/UI/MarketStore.luau` / Terminal rail. · **Finish:** draw a client-only divergent series for BLDG/NRML; never touch the truth.
3. **(in progress)** Shady tickers: a one-bar gap in the candle data. · same. · **Finish:** design it with MarketStore and TerminalUI (both assume continuity).
4. **(in progress)** Shady tickers: `[SOURCE WITHHELD]` on headlines that name BLDG/NRML. · `server/Services/News.luau`. · **Finish:** set the source in `_clientView` for a shady asset.
5. **(built 2026-10-04, L3b — see ISSUES; LeavingDo 6/6)** **THE LEAVING DO scene:** a party on the floor, interns, shades on the bull. Only the card exists. · ISSUES 2026-09-29 endings. · **Finish:** a SetPieces scene on the LEAVING_DO ending.
6. **(built 2026-10-04, L3b)** **The two FBI rigs on the boat deck** for THE FBI BOAT card. · ISSUES 2026-09-29 endings (§6.12). · **Finish:** two rigs in `BOT_FBIBoat`'s ViewportFrame.
7. **DONE (L1b, 2026-10-04).** ~~An ORDER PREVIEW in the order ticket:~~ size, estimated fill, fee and, above all, the **liquidation price**. · ISSUES 2026-09-27 terminal pass, `reference/competitors/RSE2.md`. · **Finish:** a block between the size controls and LONG/SHORT in `client/UI/Terminal.luau`.
8. **DONE (L1b, 2026-10-04): rail sparklines, OPEN + SPREAD in the metadata row, a VOL legend chip.** ~~The smaller RSE2 gaps:~~ sparklines in the asset rail, a richer metadata row, indicator legend chips. · same. · **Finish:** one at a time, measured.
9. **DONE (L1b; measured at 8 window sizes in the Client).** ~~The terminal at any interface scale and on mobile:~~ a logical canvas plus a narrow layout flip, like the Menu. · ISSUES 2026-09-27 second playtest. · **Finish:** `Terminal.luau` relayout; nothing overlaps or clips at 1366x768, at UI scale, or at phone width.
10. **DONE (L1a, 2026-10-04; measured in the Client — ISSUES "L1a: HUD, alerts, phone, menu").** ~~Leaderboard avatars~~ (`GetUserThumbnailAsync`, spawned and cached per row). · ISSUES 2026-09-27 second playtest, `client/UI/Menu.luau` setLeaderboard.
11. **A "won" flag on the leaderboard** (only if A17 says yes). · `server/Services/Save.luau`.
12. **Wire the clean desk-shop items** that A15 keeps (EXTRA_SLOT, INDICATORS, COFFEE, SECOND_MONITOR rescoped). · `Config.SHOP_ITEM_LIVE`, Trade/Terminal `Shop:has`.
13. **(built 2026-10-04, L3b: borrowed till the bell)** **The humidor and ice bucket as "take one" stations** (⚪, about 40 lines). · ISSUES 2026-09-27 props.
14. **A jailed player's camera watching the floor** (⚪, downgraded by the owner). · ISSUES 2026-10-03 lane B note.
15. **(built 2026-10-04, L3b: POOL PARTY's water)** **The POOL costume** (sunglasses over whatever is worn) is built but used by nothing. · `server/Services/NpcFactory.luau:435`.
16. **(built 2026-10-04, L3b: tools/stamp.py, shared/BuildInfo)** **A build stamp printed at boot** so a stale Studio announces itself (⚪). · ISSUES 2026-09-28.

---

## E. DONE (it looks open in old notes; verified done, do not redo)

- **Dev-panel tab rail:** it scrolls now (`client/DevPanel.client.luau:1034`, a scroller), so a 16th tab is fine.
- **The fire-drill carry flake** is a real bug, fixed deterministically: it puts the carried player down 1.8 studs in front of the firefighter. It passed every run since, including 211/211 and the 2026-10-04 sounds run.
- **The second place is wired:** `Config.PLACES.GAME = 131847111382039` (Config:2230). One file is published to both places, so there is no separate Floor sync any more.
- **Things that were finished:**
  - **Toys and stunts:** the money gun is a mesh (batch 8); BIG_CHEQUE and BRICK_PHONE have tools; the four stunts deliver; the cigar, cheque, brick phone and streak board are meshes (batch 11).
  - **Wardrobe and shop:** cosmetics are worn (Wardrobe); the bail button and the desk-shop stock counts exist.
  - **Monetization:** Purchases and ProcessReceipt are built; PASS_CHANT delivers.
- **The raccoon** no longer sits through a monitor (`seatClear`, integration 2026-10-03).
- **The solo coffee run** only rolls with 2+ players (`Fortune.luau:524`).
- **The wall TV** reads the real wire, and the crawl's width follows its copy (W5).
- **Menu:** the HUD no longer draws under the menu (plus the load-order race); the topbar is inset clear of Roblox's buttons; the CASH chip is redone; the menu has a blur; there is a SOLO setup screen; the DAY card is redesigned.
- **Desk monitors:** they are on Theme and no longer die on a missed MarketInit (MarketStore).
- **Run rules:** Day 1 is no longer free (quota anchored to the starting bank); event tiers and the day ramp; banner attribution (source and tier); a win condition / CASHOUT; margin tiers.
- **Owner calls, applied:** Wolf is bigger (14.8% day range); CASUAL FRIDAY is the poop-stained undies.
- **GRR MONDAYS** is white-out, not cyan (P1). The FACEPLATE "whoisthis" spacing is fixed in Faceplate (the phone is still B5).
- **ASSEMBLE / GROUP PHOTO** use the real bodies, with no copies (P3). The chimp's back is clean (P3).
- **Event pacing:** the EventDirector is built and tested (P2).
- **Verity:** VERA was renamed VERITY and the sign removed, per the owner (Config 3574-3579, Mechanics tests updated).
- **Audio:** music and the SFX/MUSIC sliders are wired (`client/Audio.client.luau`); there is a hover sound; audiojoiner is identified (cash register).
- **Closed by the owner's decision:** the OHLC strip / position rows at 13 px ("if it fits it fits"); leaderboard display names ("the leaderboard is fine").
- **Phone:** the desk phone is an incoming-call card (DeskCalls); the phone peeks GTA-style with a real unread badge.
- **Chairs:** upright, drivable, the dismount no longer throws them, the swivel coasts.
- **Studio stalls:** the ~340 s test failures are Studio stalling, not the code. Re-run the test; do not fix it.
