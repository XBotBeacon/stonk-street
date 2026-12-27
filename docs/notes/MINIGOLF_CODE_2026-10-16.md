# THE BACK NINE: the mini golf code (phase B, 2026-10-16)

The design is `docs/MINIGOLF_DESIGN_2026-10-16.md`. This is what phase B wrote for it.

- **Code only.** Studio was not opened, nothing was synced or uploaded, and `assets/` was not touched. Phase A, the Blender models, ran at the same time.
- **Not live.** The publish hold still applies.
- **Checked:**
  - Every new or changed file passes `stylua --syntax luau` and `lune` compile (`tools/syntaxcheck.luau`).
  - The pure sim passes all 15 pure checks under lune at full counts: 500 determinism strokes and 10,000 leak strokes.
- **Not checked:** anything in Studio. The list in §6 is for phase C.

---

## 1. The files

### New
| File | Lines | What |
|---|---|---|
| `src/shared/GolfCourse.luau` | 1-1144 | The pure core. It holds the course data in (u, v) (:126-215), the walls (:228), `power`, `pingPong`, `hold` and `aimError` (:302-340), the Park-Miller rng and the noise (:344-370), and the moving obstacles on the server clock (:378-428). It also holds the swept circle (:435-512), the no-rest zones (:520), `simulate` (:569-972), the quiet lines and rest poses (:976-1010), `preview` (:1013), the words (:1046-1110) and the world helpers (:1125-1144). It runs under lune: Vector3 is used only in the world helpers. |
| `src/shared/GolfPoses.luau` | 1-276 | The pose maths, pure: `frame(pose, el, ctx)` returns joint angles plus a root dy. It also holds the pendulum `swing` and the timed celebrations. |
| `src/server/Services/Golf.luau` | 1-1016 | The service, constructed by Interactables (`it.golf`). It covers the putter (:182), the balls (:346), the requests (:493), take (:530), address (:605), the stroke (:651), the landing (:728), holing and the cap (:754), the finish (:809), abandoning (:862), the watcher (:892), luck (:925), `onPhase` and `onPlayerRemoving` (:952-976), and `list` / `devPlace` for probes (:978-1010). |
| `src/server/Services/GolfCourseBuild.luau` | 1-655 | The boot builder. Each piece is mesh-first with a Parts fallback: felt (:162), rails (:180), tee (:208), cup and flag (:223), plaque (:254), ramp and pit (:272), windmill (:309), decking and loop (:379), lift (:433), chair (:491), rack (:536), board (:562) and ball return (:587). `build()` is at :604. |
| `src/client/GolfShot.client.luau` | 1-1306 | The client. It covers the meter, the PUTT key and STEP AWAY, the scorecard, and the course: SurfaceGuis (:177-330) and movers on the server clock (:384). It also covers the aim line (:457), address / aim / power (:515-600), input (:627-725), the rolls (:727-912), the callouts (:914-1000), the frame loop (:1036-1225) and `BS_GolfProbe` (:1227-1306). |
| `src/client/GolfPoses.client.luau` | 1-258 | The pose driver. It animates every golfer from server attributes on PreSimulation and keeps the feet down with a measured Root dy. It also does the ACE hop and the Studio `BS_GolfPoses` read-out. |
| `src/client/UI/Scorecard.luau` | 1-394 | The co-op scorecard on the right rail, sized in Scale. GuiDump name: `GolfScorecard`. |
| `src/server/Dev/GolfChecks.luau` | 1-495 | The 15 pure checks, written once. Lune and the Studio suite both run them. |
| `src/server/Dev/Tests/Golf.luau` | 1-614 | The suite `Golf`: tests 1-15 (the checks at 0.1 of lune's counts) and 16-28 (Studio e2e). |
| `tools/golf_sim_check.luau` | 1-94 | `lune run tools/golf_sim_check.luau [scale]`. It runs the 15 checks and the ace / obstacle / pit sweep for tuning. |
| `tools/build_golf.luau` | 1-12 | An Edit command-bar wrapper that builds the course for a look. |

### Changed (small hunks, each marked `-- MINI GOLF (2026-10-16)`)
| File | Lines | What |
|---|---|---|
| `src/shared/InteractDefs.luau` | 68-71, 103-110, 123, 140-142, 203-204 | `ID.GOLF` (the rack) and `ID.GOLF_BALL` (your ball). There are two kinds because a prompt spec is per kind, as with HOOP / HOOP_BALL. Also `FX.GOLF_READY / NOPE / STROKE / HOLED / ROUND / QUIT`, the `ownerOnly` field on `PromptSpec`, `PROMPTS` (TAKE A PUTTER, dist 6; PUTT, dist 5, `ownerOnly = "BSGolfOwner"`) and `COOLDOWN`. |
| `src/client/Interact.client.luau` | 615-632 | Honours `ownerOnly`: `Enabled` only for the player named in the attribute, re-synced when it changes. The rack's prompt sends `take` and the ball's sends `address`. |
| `src/server/Services/Interactables.luau` | 475-488, 625-626, 2292, 2420-2422 | Constructs `self.golf` guarded like Putt, and passes `onPhase` and `onPlayerRemoving` on. It routes `GOLF` / `GOLF_BALL` to `golf:request(plr, slot, act, req)` with the **whole** request. |
| `src/client/UI/ShotMeter.luau` | 289-369 | Additive POWER mode: `pingPong`, `setMode(m, "power")` (hides the green and good bands and adds the hatched FORCED zone and POWER / FORCED tags) and `setForced(m, from)`. `new`, `fit` and the hoop / putt paths are byte-for-byte unchanged. |
| `src/shared/EmotePoses.luau` | 49-54 | `P.joints` also finds Root, the hips, the knees and the wrists. This is additive: an emote drives only the joints its own poses name. |
| `src/server/Services/ItemArt.luau` | 317-322 | Publishes the putter template as `BS_ItemArt.GOLF_PUTTER`. The putter is **not** put in `interact.toolTemplates`: that table is the cosmetic spawn kit, and `_giveTools` would hand it to owners. |
| `src/shared/ConfigLate.luau` | 2679-2720 | `Config.INTERACT.GOLF` plus nine silent `GOLF_*` UI sound slots. It is appended just before the function's final `end`. |
| `src/server/Dev/Tests/RemoteFuzz.luau` | 260-267 | GOLF / GOLF_BALL junk: junk acts, NaN / inf aims, a string `held`, `at` = 1e300 / -inf, and a quit. |

`Inventory.luau` needed no change. The putter goes through `Interactables:_giveTool` (`unique`, `equip`), `Inventory.remove`, `Inventory.has` / `unstash` (from the bag) and `Inventory.toast`. The hotbar draws the tool's own parts.

### Deviations from the design, and why
- **AIR_G is 30, not 70.** With 70, the lune sweep needed 86% to clear the pit, which is inside FORCED. With 30 it clears from 67%, which is the design's "about 65-85%" read. The comment is in the config.
- **New knobs:** `PHYS.PIT_CLIMB` 2.5 (the speed needed to climb out over the pit's south edge), `ROUND.STROKE_FLOOR` 0.4, and the `PUTTER` block.
- **The loop keeps half the entry angle at the exit.** The design says "the exit is back on the channel line". With a perfectly straight exit, hole 3's cup (u 4.3) cannot be reached from the channel (u 2.85-3.65), so test 3 (every hole can be aced) would fail. With half the angle, an ace needs the west tee spot and a precise line.
- **The waist bends forward with a negative pitch.** The design's table wrote +0.38. EmotePoses' own LEAN_A (+0.22 leans back) settles the sign. The same pitch convention puts MAKE's lean back at +0.1.
- **The course board's SurfaceGuis are built by GolfShot.client, not Interact.client.** Interact.client only got the `ownerOnly` hunk. All golf readouts live in one place.
- **Two kinds** (GOLF and GOLF_BALL), not one. See the InteractDefs row above.

---

## 2. How a round starts (and the flow)
1. Stand by **THE PRO SHOP** rack at world (-37.3, 0, -8.9), at the north-east corner of the course, and press **E (TAKE A PUTTER)**.
   - The server gives THE EXECUTIVE PUTTER (equipped), starts the round on hole 1 and puts your ball on a free spot of tee 1.
   - The scorecard appears on the right rail.
2. Walk to your ball. **E (PUTT)** on it, or a click within 5 studs with the putter in hand, puts you over it (FX `GOLF_READY`).
3. **Aim:** mouse, A/D, the stick, or a touch drag. **Hold** click / R2 / the PUTT key, then **let go**. The cursor runs 0 → 100 → 0 over 2.2 s.
4. The server rolls the ball and every screen plays the same roll.
   - Holed: the hole's card appears, and 2 s later your ball is on the next tee.
   - At par + 3: TAKE THE MULLIGAN.
   - After hole 5: the round card. The ball drops into INTERNAL MAIL, and the putter leaves 3 s later.
5. **To leave early:**
   - QUIT on the card;
   - walk 30 studs from the course box for 15 s;
   - 180 s with no stroke;
   - or COLLAPSE.

   Any of these shows "ROUND ABANDONED. / NOBODY SAW." (the Inventory toast) and nothing is posted.

---

## 3. Dev shortcuts and the probe

### Client (Play, the tester's client): `LocalPlayer.BS_GolfProbe` (Studio only)
```lua
local f = game.Players.LocalPlayer:WaitForChild("BS_GolfProbe")
f:Invoke("take")                 -- TAKE A PUTTER (stand within 13 studs of the rack)
f:Invoke("address")              -- step up to your ball (within 6.5 studs)
f:Invoke("aim", 90)              -- world yaw in degrees: 0 = +X (east), 90 = +Z (north), -90 = south
f:Invoke("aimcup")               -- straight at this hole's cup
f:Invoke("press")  task.wait(0.7)  f:Invoke("release")   -- held 0.7 s = 64% (p = pingPong(held, 2.2))
f:Invoke("state")                -- over?, yaw, corr (the measured stance slide), charging, power,
                                 -- meter / flash / hint, dots, rolls, card:state(), callout, shake,
                                 -- movers, course, poses (GolfPoses driver: pose, el, feet fix, joints)
f:Invoke("callout", "HOLE IN ONE")   -- draw a hole's card without playing (any word, or TAKE THE MULLIGAN)
f:Invoke("cam")                  -- toggle the ball cam
f:Invoke("quit")
```
Held time to power: p = held / 1.1 up to 1.1 s, then back down. For example, 0.55 s is 50%, 0.97 s is 88% (the FORCED line), and 1.1 s is 100%.

### Server (`ServerStorage.BS_Debug`, or the test suite)
- `hook:Invoke("interact", "__get", "golf")`, then use the methods through the tests:
  - `golf:list()` gives the rounds as data.
  - `golf:devPlace(name, hole, u, v, strokes)` puts a ball anywhere, at rest.
  - `golf:_rec(name)` gives the live record.
- `golf.today` holds today's board numbers. Use `golf:_syncBoard()` after changing them.
- `GolfCourse.simulate(hole, {u, v}, yawRad, speed, serverTime, seed)` is pure and can be run anywhere. `GolfCourse.speed(p)` turns power into speed.
- `[Golf]` log lines appear in Studio for: the build report (mesh vs Parts counts and missing GLF_ names), take, every stroke (held client / server, p, aim and noisy aim, s0, **seed**, outcome, rest, seconds), holed, finished and abandoned.
- **Edit look:** run `tools/build_golf.luau` in the command bar / execute_luau (Edit). Delete `Furnishings.GLF_Course` before saving the place; boot rebuilds it anyway.
- **Tests:** `hook:Invoke("tests", "start", "Golf")`, then `hook:Invoke("tests", "summary")`.
- **Lune:** `lune run tools/golf_sim_check.luau` (about 80 s; `0.1` for a quick pass).

---

## 4. The knobs (`Config.INTERACT.GOLF`, ConfigLate :2679)

GolfCourse keeps the same numbers as its lune defaults (`GolfCourse.DEFAULT`). Change both.

| Knob | Now | What it does |
|---|---|---|
| `METER.PERIOD` | 2.2 | One trip of the cursor, up and back. Ask her whether it is too fast on a phone. |
| `METER.FORCED_FROM` | 0.88 | Where the hatched end starts; above it, the aim error grows. |
| `AIM.ERR_BASE_DEG` / `ERR_FORCED_DEG` | 0.4 / 2.5 | The aim noise: sigma, plus FORCED at 100%. |
| `PHYS.V_CAPTURE` | 7 | The speed under which a ball over the cup drops. **This is the ace-rate knob** (see the sweep). |
| `PHYS.FRICTION` | 4.6 | A 50% stroke rolls about 9 studs. |
| `PHYS.RAMP_DECEL`, `AIR_G` | 14, 30 | How hole 1's pit is cleared (from 67%). |
| `PHYS.LOOP_V`, `LOOP_COST` | 8.5, 20 | Hole 3's loop (about 59% from the tee). |
| `OBST.WINDMILL.SHUT_DEG` | 21 | The windmill is shut 47% of the time. |
| `OBST.LIFT.*` | 5 s cycle, gap 1.4, MIN_GAP 0.62 | The lift doors. |
| `OBST.CHAIR.*` | period 4.4, R 0.95, PUSH 0.8 | The chair. |
| `ROUND.CAP_OVER_PAR` | 3 | When TAKE THE MULLIGAN comes in. |
| `ROUND.NEXT_TEE_DELAY` | 2 | Seconds before the next tee. |
| `ROUND.IDLE_ABANDON`, `LEAVE_DIST`, `LEAVE_GRACE` | 180, 30, 15 | When a round counts as abandoned. |
| `LUCK.HOLE_IN_ONE` / `UNDER_PAR` / `WINDOW` / `MIN_GRANT` | 15 / 10 / 300 / 3 | Luck, halved for every grant in WINDOW. |
| `CAMERA.*` | 7 back, 4.2 up, 5 ahead, ceiling 10.8, ball-cam zoom 14 | The address camera. |
| `PUTTER.LIE_DEG` | 70 | The putter's Tool.Grip. |
| `PUTTER.STANCE_BACK` / `STANCE_ALONG` / `FACE_GAP` | 1.45 / 0.15 / 0.05 | The stance spot, and the measured slide target. |
| `SHAKE` | AMP 0.06, ROT 0.4, TIME 0.22, × 1.6 on an ace | The camera shake. |
| `UI_SOUNDS.GOLF_*` | id 0 (silent) | Nine slots: TAP, CUP, RAIL, BLADE, DING, LOOP, SHRED, CHAIR, FLAG. Go through them with her one at a time. |

Pose numbers live in `GolfPoses.luau` (the ADDRESS / CARRY tables, `SWING_SIGN`, and the `TIMED` durations).

**The lune sweep** (from the tee spots, aim within 12° of the cup, p 20-100%, 12 phases):
- Ace rate: hole 1 **13.4%**, hole 2 4.4%, hole 3 2.4%, hole 4 11.1%, hole 5 8.4%.
- Hit an obstacle: windmill 24.8%, loop fail 23.1%, doors 37.4%, chair 83.2%.
- Landed in the pit: 30.1% on hole 1.

Holes 1 and 4 ace often with V_CAPTURE 7. If gold should be rarer, try 5.

---

## 5. What every client draws, and from what
- **The course:**
  - Movers carry `BSGolfMover` (`hub`, `doorL`, `doorR`, `chair`, `flag`) plus `BSGolfHome` (and `BSGolfAxle` on the hub). The client moves them from `workspace:GetServerTimeNow()` every frame; nothing replicates per frame.
  - SurfaceGui hosts carry `BSGolfFace` (`board`, `header`, `plaque`, `flag`, `ticker`, `led`, `hr`, `loopsign`, `mail`) plus `BSFaceDir`, and the face is picked with `InteractDefs.bestFace(part, dir)`.
- **The scorecard** reads the player attributes `BSGolfOn`, `BSGolfHole`, `BSGolfStroke`, `BSGolfCard`, `BSGolfOrder` and `BSGolfLabel`.
- **The board** reads `GLF_Board`'s attributes `BSGolfBest`, `BestBy`, `BestLabel`, `BestRel`, `Aces`, `AceLast`, `On`, `OnHoles`, `Last`, `LastLabel` and `LastRel`.
- **The poses** come from the character attributes `BSGolfPose`, `PoseAt`, `ChargeAt` and `P`. The golfer's own client also sets the local, non-replicating `BS_GolfLocalPose`, `LocalAt` and `LocalP`, which win while they are newer.
- **The rolls** come from FX `GOLF_STROKE` `{ who, label, hole, stroke, order, t0, pts (u, v, h at 30 Hz), ev, rest, outcome, lip, dur, p, yaw, from }`.

---

## 6. Phase C: the exact Studio verification list
Do these in order. Studio data is read-only. Measure, don't eyeball.

**0. Sync and boot**
- Resync (or confirm Rojo has synced the 11 new files and 8 changed ones). Press Play (BROKER solo).
- The Output must show `[GolfCourseBuild] ... built: N mesh piece(s), M Parts piece(s) (no mesh yet: ...)` and no `[Golf]` / `[Interactables] Golf failed` warnings.
- Run `tests start "Golf"` and `tests start "RemoteFuzz"`. Also run `Hoop`, `Putt` (ShotMeter unchanged), `Hotbar`, `World` and `Config`.

**1. Import phase A's models** (after A uploads `_BrokeStreet_Golf`)
- `assets/import_props.luau` in Edit.
- Run `tools/build_golf.luau` in Edit. The report must list no missing `GLF_` names, or say which are missing.
- Then delete the Edit copy.

**2. Measure the build** (Play, server)
- Test 27 must pass. Check by hand the things it cannot see on meshes:
  - every mesh rail's inner face is within 0.02 of its wall line;
  - the windmill hub's axis is world Z through (-45.0, 3.2, -15.3), and its lowest tip is y 0.30 ± 0.03;
  - `GLF_LF_DoorL/R` slide along world Z and their travel is ±0.7;
  - the loop ring's radius (track) is 1.4 about (y 1.6, z -14.1);
  - the chair copy is the office's teal chair at 0.8, its five-star base about 0.95 in radius, its pivot on the felt.
- The movers must turn the right way: the blades clockwise as seen from the hole 2 tee (looking north), the doors opening at cycle second 1.2, the chair at v 2.25 at phase 0, moving north.

**3. The putter at the ball** (Play, the tester's own body, then NPC_Pitchman or a second catalogue body)
- Address, then `state`. Read `corr` (the measured slide; it should settle under 1.5) and the putter's `PTR_HeadCentre` against the ball: within 0.15, at the ball's height.
- Read `poses`: the feet must be within 0.02 of the floor (`fix` settles).
- If the shaft hangs wrong, the knobs are `PUTTER.LIE_DEG` and the Tool.Grip rotation in `Golf:_buildPutter`.
- If the back-swing goes toward the target, flip `GolfPoses.SWING_SIGN`.
- If the address bend leans back, flip the Waist sign.

**4. Clearances at runtime**
- Test 28 must pass: the vending machine's fall is 3.9 from the course, no `arrest:_route` point is on the course, and the staged spots are off it.
- **THE BRIEFCASE:** drop it repeatedly (OfficeGames) and check that `_caseOnFloor` never lands on the felt. If it does, add the course box (`GolfCourse.box()`) to its exclusions.
- Fire THE SHAKE with the course built and watch the vending machine fall clear.

**5. Play the round** with `BS_GolfProbe` (`take` → `address` → `aimcup` → `press` / `release`):
- a full round;
- each obstacle's pass and its fail;
- the pit (the next stroke capped at 55%);
- the loop's #REF!;
- a lip-out;
- the cap;
- a quit;
- a respawn mid-roll;
- a hole in one with luck while TRADING (the `[Golf] ... luck +15s` line);
- a second client watching the same roll and the poses (Test > 2 players; test 23 needs that too).

**6. Screens**
- GuiDump + `tools/guirender.py` at 1393×841 and 844×390: the scorecard (`GolfScorecard`), the meter in POWER mode, the PUTT key, STEP AWAY, and every callout (`callout` for each word).
- Every label must TextFit and be at least 11 real px, and must be clear of the hotbar, the phone, the jump button and the PUTT key.
- Edit `screen_capture` of each hole: Edit + camera only, one at a time, and reset the camera after.

**7. Write it up:** `docs/MINIGOLF_BUILT_2026-10-xx.md` and a HANDOFF section. Do not publish.

---

## 7. Unverified, and the risks for phase C
- **Nothing ran in Studio.** Every Roblox-side line (the builder, the service, the client, the poses, the scorecard) is parse-checked only. Expect a first-run fix or two.
- **Mesh pivots and part names are assumed from the design's table.** If phase A's names or pivots differ, the builder falls back to Parts for that piece and says so in the report. If a mesh is found but its pivot is off, the mesh sits wrong. Check each one against test 27 and §6.2.
- **The putter's grip and lie are maths, not measurement.** The R15 RightGripAttachment's orientation is assumed. The stance slide (`corr`) is clamped at 1.5 studs. If it pins at 1.5, the grip is wrong, not the stance.
- **Pose signs** (the Waist bend, SWING_SIGN, Root dy) are unmeasured. They are listed in §6.3.
- **The chair is a copy of a map `CHR_Chair`.** It is renamed before parenting so ChairService never sees it, and its seats are swapped for plain parts. If the map's chair is not Archivable or is huge, the Parts chair is used instead.
- **Only the felt collides**, and it has CanQuery on. Systems that test floor spots with `GetPartBoundsInBox` (SetPieces' nav grid, THE BRIEFCASE) will see the felt as occupied. That is probably what we want, but check it (§6.4).
- **The camera:** the address camera borrows CameraBeat (`golfAddress`). The ball cam sets `CameraSubject` to the local ball copy and clamps `CameraMaxZoomDistance` to 14, and both are put back 0.6 s after rest. Check that a beat starting mid-roll (an arrest, the photo) still wins.
- **Inputs:** while you address, WalkSpeed 0 turns BodyHold's controls off. W/S, right-click and B leave address, and A/D aim. Check that a phone's thumbstick does not fight the drag-to-aim.
- **`▲` on the lift's LED** uses the RobotoMono face. If it draws as a box, swap it for `UP`.
- **The 30 Hz copy and the real ball:** the real ball is hidden locally at once and by the server a round trip later. A client that misses the packet (more than 80 studs away) just sees the real ball jump to rest.
