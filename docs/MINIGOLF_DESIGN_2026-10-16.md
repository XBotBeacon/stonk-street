# THE BACK NINE: the mini golf course (design, 2026-10-16)

**What she asked for, verbatim:** "For golf, make it 10x better with windmill addons and other mini golf related things you can add, and add animations for it for putting and hitting the ball etc." She wants it figured out and done without asking her.

**What this is.** This is a design only. Nothing is built, uploaded or wired, and nothing is live (the publish hold still applies). The map numbers come from Studio, Edit mode, measured read-only on 10-16. The edit camera was put back where it was.

**Pictures:**
- `docs/mockups/minigolf/layout.png` (source `layout.html`): the top-down plan, to scale.
- `docs/mockups/minigolf/ui.png` (source `ui.html`): the screen. It shows the scorecard, power meter and aim line on desktop and on a phone, every callout, the quiet lines, the course board and a tee plaque.

**In one paragraph.** THE BACK NINE is five compact holes, total par 12, on the empty west strip of the main floor. That strip sits between the vending machine / notice board / TV wall and the trader desks, and it has no building and no walls. Each hole has one signature obstacle:
1. THE IPO: a ramp jump over a pit of shredded paper.
2. CASH FLOW: a windmill whose blades are fanned banknotes.
3. CIRCULAR REFERENCE: a loop-the-loop.
4. GOING UP: lift doors that open and close.
5. HUMAN RESOURCES: an office chair that rolls across the lane.

You take THE EXECUTIVE PUTTER from a rack, and your own ball appears on tee 1.

How a stroke works:
- You aim with a dotted line that shows ONE bounce.
- You hold for power. Moving obstacles mean timing matters.
- The server decides the roll. It is a scripted path with ray-cast rail bounces, played the same on every screen.

What you see:
- The body putts with procedural animation: address crouch, a back-swing that follows the power, the strike, the follow-through, a fist pump or a slump.
- Callouts are the hoop's title card: HOLE IN ONE / EAGLE / BIRDIE / PAR / BOGEY / TAKE THE MULLIGAN.
- A co-op scorecard lists everyone on the course.
- A course board shows BEST ROUND TODAY.
- The reward is a hole in one: a small, rate-limited luck nudge.

---

## 1. Where it goes (measured)

### 1.1 The office, as measured on 10-16 (Edit, `Workspace.BrokeStreet_Map`)
- **The floor:** x −55…55, z −48…48, top y 0. The ceiling underside is at y 12. The ceiling light panels are at y 11.39 (`CeilingLights.LightPanel`, 10 × 5). JumpHeight is 0.
- **Walls:**
  - Window wall: z −49 (south).
  - West wall: x −56; its inner face is x −55.
  - North wall: z 49. The lift is in the middle of it (`ELV_Elevator`, x −5.3…5.3).
- **Side rooms** (north side, z 14…48):
  - The **bank room**: x −55…−26, door x −44…−38 at z 13–15.
  - The **bathroom**: x 26…55, door x 38…44.
  - Between them is the lift lobby, x −25…25.
- **A free-floor grid:** a 2-stud grid over the whole floor, then a 1-stud grid over the west half, using `GetPartBoundsInBox` (y 0.05–1, 1–6.5 and 6.5–11.3). The empty band is **x −54…−36, z −26…12**. Nothing stands on it below 6.5. The wall-mounted things are:
  - `NTB_NoticeBoard`: x −54.9…−54.5, z −15.2…−8.8, y 4.5–8.5.
  - `TV_WallTV`: z −27…−17, y 3.4–9.3.
  - `VM_VendingMachine`: x −54.5…−51.9, z −4.1…0.1, 7.6 tall, facing +X.
- **Its edges:**
  - `ShopCarpet` (the shady stall's shop): x −53…−37, z ≤ −27.
  - `SHR_Shredder`: x −34.7…−32.3, z −17.9…−16.1.
  - `TraderStation_1`: x −32.6…−21, z −26.7…−17.8.
  - `TraderStation_2`: x −31…−19.4, z −16.2…−7.3.
- Screen capture (Edit, from (−33, 10.5, 2) toward (−47, 0, −18)): a large bare grey floor between the vending machine, the notice board, the TV and the red shop carpet.

### 1.2 The footprint
**x −54…−38, z −25.5…−8: 16 × 17.5 studs.** The course origin is the south-west corner. The course-local frame is **u = +X (east), v = +Z (north)**, so **world = (−54 + u, 0, −25.5 + v)**. Every number in §2 is in (u, v).

Clearances, all measured:

| Neighbour | Gap | Why it matters |
|---|---|---|
| West wall face (x −55) | 1.0 | The TV and notice board stay readable. Everything on the course is below their bottoms (3.4 / 4.5) except the windmill, which sits 9 studs off the wall. |
| Vending machine **fall zone** (THE SHAKE tips it forward, +X, about to x −44.3 over z −4.1…0.1; `OfficeGames:_pivotAt`) | 3.9 to the north edge | The machine must have room to fall and be lifted from its sides. |
| Bank room door lane (x −44…−38 at z 13) | the course ends 21 studs south of it | People walk to the cash-out room freely. |
| Shredder (x −34.7) | 3.3 to the east edge | The aisle stays. |
| Arrest patrol aisle points (desk edge + `AISLE_FAR` 4.0, so x ≥ −36.6) | outside | Patrols never need course floor. |
| Interns' `ROAM` box and the stunts floor (`FLOOR_MIN` x −30) | outside | Nothing staged by SetPieces / Stunts lands on the course. |
| HR meeting (`NEAR` (−15, 0, 24)), group photo (0, 0, 33), wet floor (0, 0, 22), bell stand (lift ±7, z ≈ 40), fire-drill evac radius 12 at the lift | far | Untouched. |
| Shop carpet (z −27) | 1.5 to the south edge | The stall keeps its rug. |
| Hoop (x 53–56) and its 48-stud max range | over 90 studs away | No shot lines cross it. |
| Ceiling light panel over x −49…−39, z −14.5…−9.5 at y 11.39 | 5.3 above the windmill top (6.1) | |

**Why not elsewhere:**
- **The lift lobby** is the most staged floor in the game: reception, the group photo, the bell stand, the interns' roam box, HR, the fire drill.
- **The bathroom** has free floor (x 37…54, z 15…40), but THE BATHROOM event shuts it and pushes everyone out.
- **The bank room** is the cash-out room.
- **The east side** is the basketball court and the corner desk.
- **A roof** would be a new building, which breaks "keep it simple".

The west strip is the one big quiet floor. It is in sight of every desk, so the course is social without being in the way.

### 1.3 Physical rules that keep it simple
- **Only the felt collides** (a 0.2-tall slab, which the body steps onto). Rails, the windmill, the lift front, the loop and the chair rail are `CanCollide = false`, `CanQuery = false`, `CanTouch = false`. The ball is scripted, so they need no physics.
- The result: players step over rails the way real mini-golfers do, no address stance is ever blocked, and pathfinding / patrol / staging checks see open floor.
- The course is **built at boot from code** (`Services/GolfCourseBuild.luau`) from the same data the physics uses (`shared/GolfCourse.luau`). This is the CornerDesk pattern, and it exists because an Edit build that was never saved is how the first corner desk vanished.
  - The meshes come from `ServerStorage.PropLibrary` through PropMesh.
  - Parts are the fallback.
  - The visuals and the physics walls cannot drift apart.

---

## 2. The holes

Felt top is y 0.2. The ball is radius **0.2** (0.4 across), so its centre rests at y 0.4. Cup radius is **0.42**. Rails are 0.25 wide and stand 0.5 above the floor. They sit outside the felt edge, and the felt edge is the physics wall. Tee mats are 1.8 × 1.0. Lanes are separated by 0.5–1.0 walkways.

| # | Name | Par | Lane (u × v) | Direction | Tee | Cup | Tee → cup |
|---|---|---|---|---|---|---|---|
| 1 | THE IPO | 2 | u 12.25–15.75, v 5.0–17.25 (3.5 × 12.25) | N → S | (14.0, 16.4) | (14.5, 6.6) | 9.8 |
| 2 | CASH FLOW | 3 | u 6.75–11.25, v 5.0–17.25 (4.5 × 12.25) | S → N | (9.0, 6.1) | (9.0, 16.0) | 9.9 |
| 3 | CIRCULAR REFERENCE | 2 | u 0.5–6.0, v 5.0–17.25 (5.5 × 12.25) | N → S | (3.25, 16.4) | (4.3, 6.4) | 10.1 |
| 4 | GOING UP | 2 | u 0.5–7.75, v 0.5–4.0 (7.25 × 3.5) | W → E | (1.5, 2.25) | (6.7, 2.7) | 5.2 |
| 5 | HUMAN RESOURCES | 3 | u 8.25–15.75, v 0.5–4.0 (7.5 × 3.5) | W → E | (9.25, 2.25) | (14.7, 1.8) | 5.5 |

**The course walks itself:**
- Hole 1 starts at the north-east corner, by the rack and the board on the aisle side.
- Hole 2 comes back north, hole 3 goes down the wall, and holes 4 and 5 run east along the south.
- Hole 5's cup is at the south-east corner, by the ball return.
- Each tee has three spots (centre and ±0.5 across the mat), so three golfers can share a tee. Balls never collide with each other.

In world terms:
- **Tees:** T1 (−40.0, −9.1), T2 (−45.0, −19.4), T3 (−50.75, −9.1), T4 (−52.5, −23.25), T5 (−44.75, −23.25).
- **Cups:** C1 (−39.5, −18.9), C2 (−45.0, −9.5), C3 (−49.7, −19.1), C4 (−47.3, −22.8), C5 (−39.3, −23.7).
- **The rack (THE PRO SHOP):** (−37.3, 0, −8.9).
- **The course board:** its centre is at (−37.7, 0, −11.5), facing +X, onto the floor.
- **The ball return:** (−37.4, 0, −23.7).

### Hole 1 · THE IPO · par 2 · "Going public. Clear the shredder."
- **Signature:** a ramp jump over THE SHREDDER.
  - **Ramp (kicker):** v 12.9 → 11.6, full width. It rises from the felt to **0.5** at the lip (v 11.6), about 21°.
  - **Pit:** v 9.4…11.6, full width. A tray of shredded paper, its surface 0.15 below the felt.
  - **Landing green:** v 5.0…9.4, then the cup.
- **The roll:**
  - Up the ramp the ball loses speed: `RAMP_DECEL` × 1.3 studs.
  - At the lip it flies a parabola: launch 21°, gravity `AIR_G`.
  - It lands past v 9.4 → it carries on with 80% of its horizontal speed and a little hop.
  - It lands in the pit → it stops within 0.2 studs: **IN THE SHREDDER**. The next stroke is at **55% max power** from where it lies.
  - It does not reach the lip → it rolls back down onto the approach.
  - From the south, the lip face is a 0.5 wall. A ball hit back north hits it, or rolls into the pit and dies there.
- **Read:** you need a firm stroke (about 65–85%). Too firm runs to the back rail and bounces back to the cup, which is the honest bail-out.

### Hole 2 · CASH FLOW · par 3 · "Timing is everything. Ask anyone."
- **Signature: the windmill.**
  - The **base** fills the lane: u 6.75…11.25, v 10.4…12.4, 2.0 tall.
  - The **tunnel** through it: u 8.4…9.6 (1.2 wide), 1.0 tall.
  - The **blades** turn on the base's south face (the side facing the tee), in the plane v 10.2:
    - the hub is at (9.0, y 3.2);
    - there are **4 blades**, each a fan of three banknotes, 0.7 wide and 2.75 long (tip radius 2.9, lowest tip y 0.3).
  - **Motion:** one turn per **6.0 s**, clockwise seen from the tee. The angle is `θ(T) = θ0 + 2π·T/6` on the **server clock** (`workspace:GetServerTimeNow()`). Every client turns its own hub from that clock, so all screens agree and nothing replicates per frame.
- **Blocked:** the tunnel is shut while any blade is within **21°** of straight down. That is 42° of every 90°, so **47% of the time**: shut 0.70 s, open 0.80 s, every 1.5 s.
  - A ball that reaches the plane v 10.2 inside the tunnel's u range while it is shut bounces back. Its v-speed is reversed × 0.45, with a ±12° seeded spread.
  - The click sound plays, and the striker gets the quiet line **BLOCKED · THE WINDMILL HAS A MEETING**.
  - Outside the tunnel's u range the base face is a plain wall.
- **Through:** the ball rolls out to the cup at (9.0, 16.0).
- **No-rest zones:** a ball that stops inside the tunnel is placed at its north mouth (it got through). A ball that stops under the blades (v 9.6…10.4) is placed at v 9.5.
- **The tower:** above the base, a navy tapered tower with white trim. A small LED ticker band reads `CASH FLOW +2.4%` (SurfaceGui; it scrolls). The cone roof is brass. The top of the blades is at y 6.1.

### Hole 3 · CIRCULAR REFERENCE · par 2 · "It has happened before."
- **Signature: a loop-the-loop.**
  - A **funnel in** from (0.5, 14.4)→(2.65, 12.9) and (6.0, 14.4)→(3.85, 12.9).
  - A **channel**, u 2.65…3.85 (1.2 wide), v 9.9…12.9.
  - The **loop** is a vertical ring in the v-y plane, radius **1.2**, centre (3.25, v 11.4, y 1.6). The track sidesteps 0.5 across the loop, so the ball does not meet itself, and the exit is back on the channel line.
  - A **funnel out** from (2.65, 9.9)→(0.5, 8.4) and (3.85, 9.9)→(6.0, 8.4), then the green and the cup.
  - The corners beside the funnels are dead decking, raised and navy.
  - A plaque on the loop says `=A1+1` (SurfaceGui).
- **The roll:**
  - Entry speed ≥ **`LOOP_V` 8.5 studs/s** at v 12.9: the ball rides the loop (a scripted 3D arc, 7.5 studs, at the speed it carries). It leaves at v 9.9 with `√(s² − LOOP_COST)`.
  - Slower: it climbs to `h = s² / (2·LOOP_G)`, falls back, and leaves the channel north at 0.8 s. The striker gets the quiet line **#REF! · IT CAME BACK**.
  - The funnel walls are ordinary rails, so a ball that misses the channel mouth bounces about the funnel.
- **No-rest zone:** a ball at rest in the channel is placed at its north mouth.

### Hole 4 · GOING UP · par 2 · "The doors are not your friend."
- **Signature: lift doors.**
  - A mini lift front stands across the lane at u 3.7…4.7. Its jambs are at v 0.5…1.55 and v 2.95…4.0.
  - Two door leaves meet at v 2.25 in the plane u 4.2.
  - Above the door, an LED panel shows a floor number counting up (SurfaceGui: `▲ 34`). A ding plays when the doors open.
- **Motion (5.0 s cycle, server clock):** shut 1.2 s → opening 0.6 s → open 2.6 s → closing 0.6 s. The gap g runs 0 → **1.4** → 0, eased.
- **The rule:** the ball crosses u 4.2 only if, at that moment, `g ≥ 0.62` **and** `|v − 2.25| ≤ g/2 − 0.2`.
  - Otherwise it hits a door leaf (restitution 0.5, u-speed reversed). The quiet line is **DOORS CLOSING · TAKE THE NEXT ONE**.
  - A ball against the jambs is a plain wall hit.
- **No-rest zone:** u 3.7…4.7. The ball is placed on whichever side it came from.

### Hole 5 · HUMAN RESOURCES · par 3 · "HR is in the area."
- **Signature: an office chair** rolls across the lane.
  - It is the game's own teal swivel chair at 0.8 scale, on a floor rail at u 12.0.
  - Its base centre runs v **1.25 ↔ 3.25**, a sine on the server clock with a period of **4.4 s**.
  - Only the five-star base collides (circle radius **0.95**); the seat is above the ball.
  - A sign on the rail's end post says HR (SurfaceGui).
- **Collision:** the sim steps it. A ball touching the moving circle reflects off it relative to the chair (e 0.6), then takes the chair's own velocity × 0.8. The ball can be swatted forward or back.
  - The quiet line is **HR WOULD LIKE A WORD**.
- **No-rest zone:** u 11.05…12.95, the chair's band. The ball is moved to the nearer side, so the chair never has to push a ball at rest.
- The cup at (14.7, 1.8) is low in the lane, so a straight shot runs past it. Aim a little down.

### Extras: the mini-golf things around the holes (cheap, all props)
- **THE PRO SHOP rack:** a brass-rimmed stand of three putters plus a wire bucket of balls. The prompt is **TAKE A PUTTER** (E).
- **The course board:** two walnut posts. The top header is THE BACK NINE with the line "FIVE HOLES. THE OTHER FOUR ARE WITH LEGAL." Under it are BEST ROUND TODAY, HOLES IN ONE TODAY, ON THE COURSE and LAST ROUND. The footer reads "SCORES ARE SELF-REPORTED. THEY ARE NOT." It faces the trading floor.
- **Tee plaques** (a small stake sign by each tee, SurfaceGui), for example `2 · CASH FLOW · PAR 3 · 9.9 STUDS · Timing is everything. Ask anyone.`
- **Flags:**
  - A navy pennant with a white number (SurfaceGui) on a white pole in each cup.
  - **The flag lifts:** when a ball drops, the pole pops up 0.6 and settles.
  - The flag goes 50% transparent while your own ball is within 3 studs of it, so you can see the cup.
- **The ball return** at the end: an INTERNAL MAIL slot box. Your ball drops through it at the end of a round.
- **Ball colours:** each golfer's ball is tinted by order on the course: white, navy, teal, coral, lemon, lilac, mint, slate. A thin navy alignment line on the ball rotates as it rolls, so the roll reads.

---

## 3. The stroke: aim, power, the server's roll

### 3.1 Aim (client)
- **Address.**
  - Hold the putter and come within **5 studs** (horizontal) of **your own** ball.
  - Press **E** (the PUTT prompt sits on your ball and only you see it; a new `ownerOnly` flag on the prompt def), or just **click** while you are that close.
  - The server checks it and sends FX `GOLF_READY`.
- **The camera** goes over the ball (Scriptable): 7 behind it along the aim line and 4.2 up, looking 5 ahead, with a 0.25 s ease. It pulls in against the walls (a ray from the ball, stopping 0.5 short of a hit) and stays under y 10.8.
- **Rotating the aim:**
  - **Mouse X:** 0.25°/px (Shift 0.06°/px). The cursor is locked while you address.
  - **A/D or ←/→:** 40°/s (Shift 10°/s).
  - **Gamepad left stick:** 90°/s with a cubic curve (L1 for fine).
  - **Touch:** drag anywhere except the PUTT key, 0.3°/px. The thumbstick is off while you address, because BodyHold's controls-off covers it.
- **The aim line** is client only:
  - white dots, 0.12 across and 0.42 apart, to the **first rail hit**, at most 10 studs;
  - then **ONE** bounce stub, 2.5 studs, at half alpha;
  - nothing past that, and nothing about obstacles, ramps or timing (real mini-golf games stop at one bounce).
  - It is drawn with `GolfCourse.preview(hole, pos, aim)`, the same wall list the server uses.
- **Leaving:** right-click / B / walking key / the step-away hint all leave address. Being held by a beat (BodyHold's HELD) also leaves it.

### 3.2 Power (client: the ShotMeter in a new POWER mode)
- **Hold** click / R2 / the round **PUTT** key on touch. The ShotMeter key goes where the hoop's SHOOT key sits, above the jump button; `ShotMeter.fit` already places it.
- **The cursor runs 0 → 1 → 0** in a ping-pong with `PERIOD` 2.2 s. Release sets **power p**. You are never forced to let go, unlike the hoop's auto-release.
- **No green band.** On a course, the timing that matters is the obstacles'.
- **The last 12%** of the bar is hatched grey: **FORCED**. Above `FORCED_FROM` 0.88 the aim error grows (§3.3).
- A tap under `TAP_TIME` 0.12 s is no stroke. The flash above the bar shows the percentage in white.
- **The back-swing in the body follows the cursor live** (§4), so a watcher sees how hard you are about to hit.
- **The new ShotMeter API is additive** (the hoop and the desk putt are unchanged):
  - `ShotMeter.setMode(m, "power")`
  - `ShotMeter.setForced(m, from)`
  - `ShotMeter.pingPong(t, period) -> p`, a pure function shared with the server through `GolfCourse.power`.

### 3.3 The server decides
- **The request:** the client sends `InteractRequest { kind = "GOLF", act = "stroke", held, aim, at }`.
  - `held`: the client's hold time.
  - `aim`: world yaw in radians.
  - `at`: the client's `workspace:GetServerTimeNow()` at release.
- **The hold** is checked as the hoop does it: the server times the gap between `charge` and `stroke`, and takes the client's `held` only within `HOLD_SLACK`. Then `p = GolfCourse.power(held)`. In the shredder pit, `p` is × 0.55.
- **Contact time:** `T0 = clamp(at, now − LAG_MAX 0.25, now) + DOWNSWING 0.16`. The player's release, not the network, decides where the blades are.
- **Noise** from a server `Random`:
  - aim error σ = `0.4° + 2.5° · max(0, p − 0.88)/0.12`;
  - power ±2%.
  - The seed is logged.
- **Speed:** `s0 = V_MIN 2 + p·(V_MAX 16 − V_MIN)`. On the felt the ball rolls `s²/(2·FRICTION)`: with FRICTION 4.6, a 50% stroke rolls about 9 studs and a full stroke about 28 before rails.
- **The sim:** `GolfCourse.simulate(hole, startPos, yaw, s0, T0, rng)` is pure, deterministic and shared with the clients.
  - **Integrator:** a fixed step `DT = 1/240`, a swept circle (r 0.2) against the hole's wall segments. The walls are offset by r, with round caps at the ends.
  - **Rails:** restitution `RAIL_E` 0.78, tangential × 0.95.
  - **Friction:** felt `FRICTION` 4.6, the pit `SHRED_FRICTION` 30.
  - **Zones:** the ramp and its flight, the loop, the windmill plane, the door plane, the chair circle (all as in §2), and the cup.
  - **The cup:**
    - centre within `CUP_R` and speed < **`V_CAPTURE` 7** → **IN** (it drops over 0.25 s);
    - centre within 0.5·`CUP_R` and faster → **lip out**: it hops over, the heading turns ±15–35° (seeded), and the speed is × 0.75;
    - nearer the edge (0.5…1.0·`CUP_R`) and faster → it **horseshoes** round, turning 40–70° and slowing.
    - A lip out that comes to rest within 1.5 studs gets the quiet line **LIP OUT · TOO FIRM**.
  - **Rest:** speed under `REST_V` 0.25. The ball is then moved out of any no-rest zone (§2). The hard cap is `MAX_T` 14 s.
- **The sim returns:**
  - `pts`: the ball centre at **30 Hz**, in course-local studs rounded to 0.01. Height is included for the ramp, the loop and the cup.
  - `ev`: `{t, kind, u, v}` for `rail`, `blade`, `door`, `chair`, `ramp`, `land`, `pit`, `loop`, `loopfail`, `lip`, `cup`.
  - `rest` and `outcome` (`IN`, `REST`, `PIT`).
  - At 6 s that is about 180 points, which is well under a kilobyte. Sending the samples instead of re-simulating on every client keeps the clients exact, moving obstacles and all.
- **One ball in flight per golfer.** A stroke during a roll is ignored, like the hoop.

### 3.4 What every client sees
- **The packet:** FX `GOLF_STROKE` goes to everyone: `{ who, label, hole, stroke, t0, pts, ev, rest, outcome, p, yaw }`. `who` is Player.Name and `label` is DisplayName.
- **The ball leaves the player:**
  - the server hides **your** ball part (Transparency 1);
  - every client rolls a local copy along `pts` (Catmull-Rom between samples, timed by `t0` on the server clock), turns the alignment line by the distance rolled, and plays the event sounds;
  - at the end the server shows the real ball at `rest`.
  - If a packet arrives after `t0` (a slow connection), the copy starts mid-path at the right place. It never plays slower.
- **The next stroke starts at the ball.** You walk to it; the prompt is on it.
- **Callouts:** **IN** → the hole callout (§5.2). An obstacle event → the quiet line, to the striker only.
- **Ball cam** (an option, on by default, toggled with **C** / Y on a gamepad / a tap on the scorecard's footer). While your ball rolls, `Camera.CameraSubject` = your local ball copy, on the ordinary Custom camera, so you can still turn it. Zoom is clamped to 14. Back to the Humanoid 0.6 s after rest. That is all, and it is subtle on purpose.

---

## 4. The putter and the animations

### 4.1 How bodies are posed here (and why this reuses it)
- **The rule in this codebase** (`shared/EmotePoses.luau` header, `PoseTag`, `Mechanics.client` `emote_drive`): **write `Motor6D.Transform` on `RunService.PreSimulation`**. That runs after the Animator and before physics.
- It works on both Motor6D bodies and the catalogue's AnimationConstraint bodies (bending C0 is undone on those).
- **A Transform written on one machine is seen only there**, so **every client drives every golfer's pose itself** from replicated state.
- No Animation asset uploads.

### 4.2 Replicated state (server-set attributes on the golfer's character)
- `BSGolfPose`: `CARRY` | `ADDRESS` | `CHARGE` | `STRIKE` | `WATCH` | `MAKE` | `ACE` | `MISS` | `LIPOUT` | `SHRUG`.
- `BSGolfPoseAt`: server time the pose began.
- `BSGolfChargeAt`: server time of `charge`. **Watchers compute the live power themselves** with the same `GolfCourse.power(now − chargeAt)` ping-pong, so the back-swing needs no per-frame traffic.
- `BSGolfP`: the final power at strike.

The golfer's own client does not wait for these. It poses at once and the attributes catch up.

### 4.3 The driver: `src/shared/GolfPoses.luau` (pure pose maths) + `src/client/GolfPoses.client.luau` (the driver)
- **Joints:** the six EmotePoses already finds, plus `Root` (LowerTorso), `RightHip`, `LeftHip`, `RightKnee`, `LeftKnee`, `RightWrist`, `LeftWrist`. `P.joints` is extended by name, and the discovery code is the same.
- **R6 fallback:** shoulder pitch only, no crouch.
- **Each frame:** target CFrames per joint, a critically damped blend (rate 18/s), and the timeline poses (STRIKE / FOLLOW) on exact curves.
- Angles are `{pitch, yaw, roll}` as in `EmotePoses.rot` (the left side mirrors yaw and roll). Every value below is a starting point and **must be calibrated on NPC_Pitchman and the owner's own avatar by measuring**, the way EmotePoses was.

| Pose | Joints (rad) | Notes |
|---|---|---|
| **CARRY** (putter in hand, walking) | RightShoulder {0.25, 0, 0.05}, RightElbow {0.35} | Overrides Animate's toolnone arm-out. Only the right arm, so the walk plays. Tool.Grip hangs the club down and back like a cane. |
| **ADDRESS** (side-on, slight crouch) | Waist {0.38}, Neck {−0.35} (eyes on the ball), both Shoulders {0.55, 0.32, 0} (forward and in, so the hands meet), RightElbow {0.20}, LeftElbow {0.25}, both Hips {0.30}, both Knees {−0.45} (check the sign: the foot must go back), Root dy −0.28, pitch 0.10 | **Feet planted, measured:** after the first posed frame, the driver reads the foot Y drop and corrects Root dy until the feet are within 0.02 of the floor. It caches that per rig. |
| **CHARGE(p)** (back-swing scaled by power) | pendulum α = −(0.12 + 0.55·p): Waist roll += 0.55α (shoulder rock), both Shoulders roll += 0.45α in the **same world direction** (in EmotePoses terms, opposite signs right/left, because the left side mirrors), Neck roll −= 0.55α (the head stays still), Wrists pitch +0.1·p | Follows the meter cursor live, so the putter visibly rises and falls with the ping-pong. |
| **STRIKE** | α from the back-swing to **0** in `DOWNSWING` 0.16 s, ease-in quad | Contact at α = 0 = `T0` (§3.3). The tap sound plays there. |
| **FOLLOW** | α → +(0.7·\|α_back\| + 0.1) in 0.22 s, ease-out, hold 0.5 s | Then the head turns down the line (Neck yaw up to 1.1). |
| **WATCH** (the ball rolling) | Waist 0.38 → 0.20 (stands up a little), Neck yaw/pitch **track the ball** each frame (clamped ±1.3 / ±0.5) | The putter lowers to the CARRY angle. |
| **MAKE** (par or better) | RightShoulder {2.4, 0.2, 0}, RightElbow {1.7} → {2.0}/{1.2}, two pumps 0.18 s apart, Waist {−0.1}, Neck {0.15} | The putter goes up with the fist. 0.9 s. |
| **ACE** (hole in one) | Both Shoulders {2.9, 0, 0.25} (arms up), plus the hoop's hop (`HOP_SPEED` push on the root; JumpHeight is 0) | 1.2 s, then MAKE's second pump. |
| **MISS** (bogey or worse, the pit, a #REF!) | Neck {−0.5}, Waist {0.22}, Shoulders roll in 0.15, RightWrist pitch two taps of the putter head on the felt | 1.0 s slump. |
| **LIPOUT** | Both Shoulders {2.6, 0.9, 0}, Elbows {2.3} (hands on head), then a 0.8 s slump | |
| **SHRUG** (blocked by the windmill / doors / HR) | Both Shoulders {0.6, 0, 0.6}, Elbows {1.4} (palms up) | 0.7 s |

### 4.4 Standing at the ball
- **Facing:** for aim direction **A** (horizontal unit), a right-handed golfer faces **F = (−A.z, 0, A.x)**. That puts the target on the golfer's left: rightVector = F × Y = −A.
- **The stance spot:** `ball − F·1.45 + A·0.15`.
- **While addressing:** WalkSpeed 0 and AutoRotate off (BodyHold already treats WalkSpeed 0 as held and turns the controls off). The client sets its own HRP CFrame each frame as the aim rotates, so the body orbits the ball.
- **The measured correction:** after the ADDRESS pose has drawn once, the client reads the putter's `PTR_HeadCentre` attachment. It slides the HRP so the putter face sits **0.05 behind the ball on −A, at the ball's height**, then keeps that offset. No hand-tuned IK.
- **No collision:** obstacles do not collide with bodies, so the stance is never blocked. Standing in the windmill's base is allowed and reads as fine at mini-golf scale.
- **Left-handed** is a later option: mirror F and the poses.

### 4.5 The putter Tool: THE EXECUTIVE PUTTER
- **Inventory key:** `GOLF_PUTTER`, given through `Inventory.give`. It counts in the three-slot hotbar. The hotbar picture is a 3D picture (the rule since 10-14) via ItemArt.
- **Parts:**
  - `Handle`: the grip, a black wrap with a navy band.
  - `PTR_Shaft`: chrome, 2.9.
  - `PTR_Head`: a brass blade head, 0.7 × 0.22 × 0.26, with a white sight line.
- **Attachments:** `PTR_HeadCentre` (the face centre) and `PTR_Hand` (the grip point).
- **Tool.Grip:** set so the shaft hangs at a 70° lie from RightGripAttachment at ADDRESS. CARRY uses the same Grip; the arm pose does the cane look.
- The left hand is placed by the pose. The hands meet on the grip within about 0.15, close enough at Roblox scale.

---

## 5. Scoring and flow

### 5.1 A round
1. **TAKE A PUTTER** at THE PRO SHOP rack.
   - The server gives the putter, starts your round (`hole 1, strokes 0`), and puts your ball on a free spot of tee 1.
   - Refusals:
     - a full hotbar: the Inventory toast;
     - you are already on the course: you get your putter back if you lost it;
     - `MAX_GOLFERS` 8 already on the course: COURSE FULL. TRY AFTER THE MEETING.
     - COLLAPSE, or while held by a beat.
2. **Play strokes** (§3). Each stroke counts.
3. **Holed** → the hole callout (§5.2) and the scorecard cell. After `NEXT_TEE_DELAY` 2.0 s your ball appears on the next tee.
4. **The cap:** at **par + 3** strokes without holing, the ball is picked up and the quiet card **TAKE THE MULLIGAN** shows (line `HOLE 2 · CASH FLOW · SCORED 6`, chip `THE WINDMILL · UNDEFEATED`, or the hole's own villain). The hole scores par + 3 and the ball goes to the next tee.
5. **After hole 5** → the round card:
   - title: `2 UNDER` / `EVEN PAR` / `3 OVER`;
   - line: `THE BACK NINE · 10 STROKES`;
   - chip: `BEST TODAY 9 · BEACON`; the gold value only when it is today's best.
   - The ball drops into the ball return. The putter leaves the hotbar 3 s later (`Inventory.remove`).
   - The board updates.
6. **Leaving early:**
   - the **QUIT** item on the scorecard;
   - more than `LEAVE_DIST` 30 studs from the course box for `LEAVE_GRACE` 15 s;
   - `IDLE_ABANDON` 180 s with no stroke.
   - Any of these → `ROUND ABANDONED. NOBODY SAW.` (a toast). The ball is removed, the putter is taken back, and nothing is posted.
   - Death or respawn keeps the round: the ball stays put and the putter comes back via Inventory.
   - Player removing → everything of theirs goes.

### 5.2 Callouts: the ShotFX title card, as the hoop has it
- **Words:**
  - a 1 on any hole = **HOLE IN ONE**;
  - otherwise by strokes − par: −2 **EAGLE**, −1 **BIRDIE**, 0 **PAR**, +1 **BOGEY**, +2 **DOUBLE BOGEY**.
  - At the cap: **TAKE THE MULLIGAN** (quiet).
- **Line:** `HOLE 2 · CASH FLOW · 3 STROKES`.
- **Chip:** `ROUND −1 · THRU 2`; on a lucky hole in one, `LUCK +15s · ROUND −2`.
- **Gold:** the rule is gold only for HOLE IN ONE and EAGLE, and the luck value is gold. Everything else is white or grey. Gold must be rare.
- **Shake** (the hoop's `ShotFX.shake`): par or better only. AMP 0.06 / ROT 0.4° / 0.22 s, × 1.6 on a hole in one.
- **Sparkle:** a cup burst for everyone on a make (`ShotFX.sparkle` at the cup ring); gold on a hole in one, white otherwise.
- **Quiet lines** (`ShotFX.callout{quiet=true}`, the striker only, no shake):

  | Line | When |
  |---|---|
  | `BLOCKED · THE WINDMILL HAS A MEETING` | the windmill shut the tunnel |
  | `IN THE SHREDDER · NEXT STROKE 55%` | the ball stopped in the pit |
  | `#REF! · IT CAME BACK` | the loop failed |
  | `DOORS CLOSING · TAKE THE NEXT ONE` | a lift door hit |
  | `HR WOULD LIKE A WORD` | the chair hit |
  | `LIP OUT · TOO FIRM` | a lip out that rests within 1.5 studs |

- **Everyone nearby** (`SEE_DIST` 80) on a hole in one: one toast `BEACON MADE A HOLE IN ONE ON CASH FLOW.` (HudQueue's flavour lane, so it goes to the phone).
- All copy is deadpan, PG-13 and has no exclamation marks.

### 5.3 The scorecard (UI; mock `ui.png` A and B)
- **Where:** the right rail under the heat chip (the HudZones `status` lane), clear of the hotbar (bottom-left), the put-away phone and the jump button. Measured in the mock: the phone card ends at y 184, and the PUTT key starts at 208.
- **Size:** 214 px wide at k 1 (× 1.6 on desktop, ONE HUD).
- **Contents:**
  - the header `THE BACK NINE` and `HOLE 2 · PAR 3`;
  - rows HOLE / PAR, then **every golfer on the course** (you first, at most 4 rows; the rest are summarised `+2 MORE`), then a TOT column relative to par (`E`, `−1`, `+2`).
  - Under par is **circled**, over par is **boxed** (real scorecard marks), and a hole in one is the **only gold** (a filled circle).
  - The current hole's column is lit (white at 7%).
  - Footer: `STROKE 1` and `BALL CAM ON · C`.
- **The data:** player attributes `BSGolfHole`, `BSGolfStroke`, `BSGolfCard` (e.g. `"1,3,-,-,-"`) and `BSGolfOn`. Labels come from DisplayName; the key is Player.Name.
- Scale only (UI rule: Scale, not Offset). Nothing under 11 real px on a phone.
- While the terminal is open the card steps aside, as the HUD does.

### 5.4 The course board (mock `ui.png` D)
A SurfaceGui on `GLF_Board`'s face, built by the client like the hoop's streak board. The hoop's `bestFace` lesson: pass the panel's own LookVector.
- **BEST ROUND TODAY:** the number is gold, plus `BEACON · 3 UNDER`. Ties go to whoever set it first.
- **HOLES IN ONE TODAY:** the count plus `LAST: ALEX · CASH FLOW`.
- **ON THE COURSE:** the count plus the holes they are on.
- **LAST ROUND:** the score, who, and the relation to par.
- **Today** is the trading day: PREP resets it, like the hoop's BEST TODAY. The values are server attributes on the board model (`BSGolfBest`, `BSGolfBestBy`, `BSGolfBestLabel`, …). The label travels in the record (names convention).

### 5.5 Rewards (small; the economy rules hold)
- **No cash and no Bank.** Cash never becomes Bank, and golf pays nothing.
- **Luck** goes through the hoop's own handler (`Fortune:addLuck` via `Interactables._luckHandler`), only while TRADING, behind `GOLF.LUCK.ENABLED`:
  - **HOLE IN ONE: 15 s.**
  - **A round under par: 10 s.**
  - Per player it halves for every lucky grant inside 300 s (15, 8, 4, then nothing under `MIN_GRANT` 3).
- **A badge later:** `HOLE_IN_ONE` (a slot with id 0 in the badge config; docs/notes/BADGES_SETUP.md), awarded on the first hole in one.
- **Later sinks** (cosmetics only): ball skins in the DeskShop (gold ball, ticker ball, a stress ball). A PUTTING_GREEN owner's ball could carry their desk number. Not in this build.

### 5.6 Co-op
- Up to 8 golfers, each with their own ball. Balls ignore each other and ignore bodies.
- Everyone sees everyone's rolls and poses.
- The scorecard lists everyone on the course, so a group round reads as one card without a lobby or a party mode.
- It works solo exactly the same.

---

## 6. Models to make in Blender

**The pipeline:** `assets/blender/props/golf_course.py` (batch 18, built like `batch17.py`: `bs` + the batch12 helpers, front −Y, Z up, 1 unit = 1 stud, a REF part per model, previews, FBX, colormap JSON, REF lines).
- Bundle `_BrokeStreet_Golf`, uploaded under the group; record the id in `assets/uploaded.json`.
- `assets/import_props.luau` gains the `GLF_` prefix and pivots.
- **Low poly:** every model under 5k tris. House palette:
  - navy 27,39,80
  - felt 46,107,69
  - rail white 233,237,246
  - brass 170,118,46
  - walnut 92,58,34
  - banknote green 207,227,196 with darker 46,90,58 print
- **No regulated imagery.** The banknotes are a made-up STONK note with a bull silhouette, not a real currency or portrait. No tobacco, alcohol, drugs, weapons or gambling anywhere.
- **All text is SurfaceGui**, not modelled: flags, plaques, the ticker, the LED panel, the HR sign and the board.

| Model | Size (studs) | Parts (moving parts in bold) | Pivot / REF | Tris |
|---|---|---|---|---|
| `GLF_Windmill` | base 4.5 × 2.0 × 2.0 (tunnel 1.2 × 1.0), tower to 4.6, roof to 5.6 | `GLF_WM_Base` (with the tunnel bored through), `GLF_WM_Tower` (tapered octagon, white trim, a door and two windows), `GLF_WM_Ticker` (a band for the SurfaceGui), `GLF_WM_Roof` (brass cone), **`GLF_WM_Hub`** (the hub cap + 4 blades, each a fan of 3 banknotes 0.7 × 2.75; **one part, it rotates about its own −Z**) | Base bottom centre. The hub's pivot is its axle centre, (0, 3.2, −0.2) off the base front. | ≤ 3.5k |
| `GLF_Putter` | 3.2 long | `Handle` (grip), `PTR_Shaft`, `PTR_Head` (brass blade 0.7 × 0.22 × 0.26, a white sight line); attachments `PTR_HeadCentre`, `PTR_Hand` | The grip point | ≤ 700 |
| `GLF_Ball` | ⌀ 0.4 | `GLF_BallBody` (white), `GLF_BallLine` (thin navy alignment band, **turns with the roll**) | Centre | ≤ 300 |
| `GLF_Cup` | ⌀ 0.84, 0.3 deep | `GLF_CupLiner` (a white ring rim + a dark well) | The rim centre, flush with the felt | ≤ 250 |
| `GLF_Flag` | pole 2.4, pennant 0.6 × 0.4 | `GLF_FlagPole`, **`GLF_FlagCloth`** (a blank panel for the number SurfaceGui; the pole **lifts** 0.6 on a make, as a tween) | The pole foot | ≤ 250 |
| `GLF_Rail` kit | 2.0 × 0.25 × 0.3 (on the felt) | `GLF_RailStraight` (bevelled bar, white cap line, two brass screw heads; tiles and stretches on X), `GLF_RailPost` (end / corner post 0.35 sq.), `GLF_RailBend45` | Bar centre bottom | ≤ 200 each |
| `GLF_TeeMat` | 1.8 × 1.0 × 0.05 | `GLF_TeeMat` (rubber mat, three tee dots, a navy edge) | The mat centre | ≤ 150 |
| `GLF_TeePlaque` | plate 0.9 × 0.5 on a 1.0 stake | `GLF_PlaqueFace` (SurfaceGui), `GLF_PlaqueStake` | The stake foot | ≤ 150 |
| `GLF_Ramp` | 3.5 × 1.3, 0.5 lip | `GLF_RampWedge` (felt top, navy sides, a white lip stripe) | Rear bottom centre | ≤ 200 |
| `GLF_ShredPit` | 3.5 × 2.2, 0.15 deep | `GLF_PitTray`, `GLF_PitShreds` (a few hundred instanced paper strips, merged) | The tray centre | ≤ 3k |
| `GLF_Loop` | ring r 1.2, track 0.9 wide, a 0.5 sidestep | `GLF_LoopTrack` (two rails + a base strip), `GLF_LoopStand` (two white legs and a plaque panel for `=A1+1`) | Ring centre at the floor | ≤ 2.5k |
| `GLF_LiftFront` | 4.0 wide × 3.2 tall × 1.0 deep | `GLF_LF_Frame` (brushed steel jambs and header, like `elevator.py`), `GLF_LF_Panel` (the LED SurfaceGui), **`GLF_LF_DoorL` / `GLF_LF_DoorR`** (slide ±0.7 along v) | The floor centre of the door plane | ≤ 1.5k |
| Chair (reuse) | 0.8 × the office chair | The existing teal office chair mesh (`office_chair.py`), whole, **slides along its rail** | Base centre | (existing) |
| `GLF_ChairRail` | 3.6 × 0.3 | `GLF_RailSlot` (a floor slot with end stops), `GLF_HRPost` (end post with an HR panel) | The slot centre | ≤ 300 |
| `GLF_ProShop` | 1.0 × 1.0 × 1.4 | `GLF_RackStand` (brass-rimmed navy stand), `GLF_RackPutters` (three putters, static), `GLF_RackBucket` (wire bucket of 12 balls) | The floor centre | ≤ 2k |
| `GLF_Board` | 4.2 wide × 5.2 tall | `GLF_BoardPosts` (walnut), `GLF_BoardHeader` (SurfaceGui), `GLF_BoardFace` (SurfaceGui, 504 × 300 canvas), a small pitched cap | The floor centre, face +X | ≤ 800 |
| `GLF_BallReturn` | 0.8 × 0.6 × 1.0 | `GLF_ReturnBox` (steel box, a slot, an INTERNAL MAIL label panel) | The floor centre | ≤ 300 |

**What the code builds from Parts** (no mesh needed): the felt slabs (Fabric, felt green, 0.2 thick), the dead-corner decking on hole 3, the walkways (left as bare floor), and the hidden physics references.

---

## 7. Build plan: three agents

### Phase A: Blender models + upload (agent A, independent)
1. Write `assets/blender/props/golf_course.py` (batch 18) with every model in §6. Build them all and check the tris and REF lines.
2. Self-review the previews (`assets/preview/GLF_*.png`) and make a contact sheet at `docs/mockups/minigolf/models.png`. The windmill should read as a windmill from 15 studs, and the banknotes should read as money and not as leaves.
3. Bundle `_BrokeStreet_Golf.fbx` and upload it under the group. Record it in `assets/uploaded.json`, and extend `assets/import_props.luau` (the `GLF_` prefix, the PIVOTS, IMPORT_NAMES).
4. Hand-off doc `docs/BLENDER_GOLF_2026-10-xx.md`: the REF table (name, REF part, AT point, the moving part and its axis), and the colour table for code recolouring.

### Phase B: code (agent B, independent; it builds a Parts course until the meshes land)
**Files to create**
- `src/shared/GolfCourse.luau`: the pure core.
  - The course data: the origin, the five holes, walls, tees, cups, zones, obstacles and no-rest zones.
  - `power(held)` (the ping-pong).
  - `bladeAngle(T)` / `windmillShut(T)` / `doorGap(T)` / `chairAt(T)`.
  - `simulate(...)` and `preview(...)`.
  - `scoreWord(strokes, par)` and `relLabel(n)`.
- `src/server/Services/Golf.luau`: the service, owned by Interactables like Putt (`self.golf`).
  - Round state, the rack, the ball parts in `Workspace.BS_Golf.Balls`, validation, the sim call, FX, scoring, the cap, abandon / idle / leave, the board attributes, luck, `onPhase` (PREP resets today), `onPlayerRemoving`, `list()` for probes, and `[Golf]` log lines in Studio.
- `src/server/Services/GolfCourseBuild.luau`: builds `Workspace.BrokeStreet_Map.Furnishings.GLF_Course` at boot from GolfCourse data, with meshes via PropMesh and Parts as the fallback (the CornerDesk pattern). It also builds the rack, board and ball return.
  - It tags the rack (`BS_Interact`, kind GOLF, `BSGolfRole = "rack"`) and the board.
  - The `tools/build_golf.luau` command-bar wrapper runs the same build in Edit, for a look.
- `src/client/GolfShot.client.luau`: address, aim input, the camera, the aim line, ShotMeter in power mode, the PUTT key, local ball copies along `pts`, the obstacles turning on the server clock (the hub, the doors, the chair, the LED, the ticker), callouts / quiet lines / sparkles / shake, ball cam, the flag lift, and the Studio probe `LocalPlayer.BS_GolfProbe` (`address`, `aim deg`, `press`, `release`, `state`, `callout word`).
- `src/shared/GolfPoses.luau` + `src/client/GolfPoses.client.luau`: §4.
- `src/client/UI/Scorecard.luau`: §5.3, GuiDump-able.
- `src/server/Dev/Tests/Golf.luau` and `tools/golf_sim_check.luau` (lune).

**Files to touch (small hunks, each marked `-- MINI GOLF (2026-10-xx):`)**
- `src/shared/InteractDefs.luau`:
  - `ID.GOLF`;
  - `FX.GOLF_READY / GOLF_NOPE / GOLF_STROKE / GOLF_HOLED / GOLF_ROUND / GOLF_QUIT`;
  - `PROMPTS[GOLF]`: the rack is TAKE A PUTTER (dist 6); the ball is PUTT (dist 5, `ownerOnly = "BSGolfOwner"`);
  - `COOLDOWN[GOLF]`.
- `src/client/Interact.client.luau`: honour `ownerOnly` when it builds a prompt from a tag, and build the course board's gui.
- `src/server/Services/Interactables.luau`:
  - construct `self.golf` (guarded);
  - route `kind == ID.GOLF` → `self.golf:request(plr, slot, act, req)`. The **whole req** goes, because golf needs `aim` and `at`; the putt only passes `held`.
  - pass on onPhase and onPlayerRemoving.
- `src/client/UI/ShotMeter.luau`: an **additive** POWER mode (`setMode`, `setForced`, `pingPong`). The hoop and putt paths are untouched.
- `src/client/UI/ShotFX.luau`: nothing new. It is used as it is (`callout`, `quiet`, `shake`, `sparkle`, `glow`).
- `src/server/Services/Inventory.luau` + `ItemArt`: the `GOLF_PUTTER` item and its 3D picture.
- `src/shared/EmotePoses.luau`: `P.joints` learns the extra joint names (additive).
- `src/server/Dev/Tests/RemoteFuzz.luau`: GOLF lines in the InteractRequest case.
- `src/shared/ConfigLate.luau`: **append only** (lane rule), the block below.

**Remotes:** nothing new. `InteractRequest { kind = "GOLF", act, ... }` with these acts:

| Act | Fields | What it does |
|---|---|---|
| `take` | `slot` = the rack | start a round |
| `address` | | step up to your ball |
| `charge` | | the back-swing starts |
| `stroke` | `held`, `aim`, `at` | the stroke |
| `cancel` | | the back-swing is dropped |
| `leave` | | step away from the ball |
| `quit` | | abandon the round |

`InteractEffect` carries the FX above.

**The config block** (appended at the end of `ConfigLate.luau`):
```lua
-- MINI GOLF (2026-10-xx): THE BACK NINE (docs/MINIGOLF_DESIGN_2026-10-16.md)
Config.INTERACT.GOLF = {
	ENABLED = true,
	ORIGIN = Vector3.new(-54, 0, -25.5),   -- the course's SW corner; u = +X, v = +Z
	FELT_Y = 0.2, BALL_R = 0.2, CUP_R = 0.42,
	ADDRESS_DIST = 5, MAX_GOLFERS = 8,
	METER = { PERIOD = 2.2, TAP_TIME = 0.12, HOLD_SLACK = 0.08, FORCED_FROM = 0.88 },
	AIM = { ERR_BASE_DEG = 0.4, ERR_FORCED_DEG = 2.5, POWER_JITTER = 0.02,
		MOUSE_DEG_PX = 0.25, FINE = 0.25, KEY_DEG_S = 40, STICK_DEG_S = 90, TOUCH_DEG_PX = 0.3,
		LINE_MAX = 10, BOUNCE_STUB = 2.5 },
	PHYS = { V_MIN = 2, V_MAX = 16, FRICTION = 4.6, RAIL_E = 0.78, RAIL_T = 0.95, REST_V = 0.25,
		V_CAPTURE = 7, DT = 1 / 240, SAMPLE_HZ = 30, MAX_T = 14,
		RAMP_DECEL = 14, AIR_G = 70, LAND_KEEP = 0.8, SHRED_FRICTION = 30, SHRED_POWER = 0.55,
		LOOP_V = 8.5, LOOP_G = 30, LOOP_COST = 20, LOOP_BACK = 0.8 },
	SWING = { DOWNSWING = 0.16, FOLLOW = 0.22, LAG_MAX = 0.25 },
	OBST = {
		WINDMILL = { PERIOD = 6, BLADES = 4, SHUT_DEG = 21, E = 0.45, SPREAD_DEG = 12 },
		LIFT = { PERIOD = 5, SHUT = 1.2, MOVE = 0.6, GAP = 1.4, MIN_GAP = 0.62, E = 0.5 },
		CHAIR = { PERIOD = 4.4, V0 = 1.25, V1 = 3.25, R = 0.95, E = 0.6, PUSH = 0.8 },
	},
	ROUND = { CAP_OVER_PAR = 3, NEXT_TEE_DELAY = 2.0, IDLE_ABANDON = 180, LEAVE_DIST = 30, LEAVE_GRACE = 15,
		PUTTER_BACK_DELAY = 3 },
	LUCK = { ENABLED = true, HOLE_IN_ONE = 15, UNDER_PAR = 10, WINDOW = 300, DECAY = 0.5, MIN_GRANT = 3 },
	CAMERA = { BALL_CAM = true, BACK = 7, UP = 4.2, AHEAD = 5, CEIL = 10.8, ZOOM_MAX = 14, EASE = 0.25 },
	SHAKE = { AMP = 0.06, ROT = 0.4, TIME = 0.22, ACE = 1.6 },
	SEE_DIST = 80,
}
-- silent slots, ask her for each one (the sound feedback loop); unknown clips go on the dev soundboard
for _, k in ipairs({ "GOLF_TAP", "GOLF_CUP", "GOLF_RAIL", "GOLF_BLADE", "GOLF_DING", "GOLF_LOOP",
	"GOLF_SHRED", "GOLF_CHAIR", "GOLF_FLAG" }) do
	Config.UI_SOUNDS[k] = Config.UI_SOUNDS[k] or { id = 0, volume = 0.6 }
end
```

**Tests (`Tests/Golf.luau`, plus the lune sweep)**

*Pure (lune + Studio):*
1. **Determinism:** the same inputs give identical `pts` / `ev` / `rest`, checked bitwise over 500 random strokes.
2. **No leaks:** 10,000 random strokes (any spot on the felt, any aim, p 0–1, any T0) never leave a hole's felt polygon, never end inside a wall, and always end within `MAX_T`.
3. **Every hole can be aced:** a search over aim × power × T0 finds a hole in one on each hole.
   - Holes 2, 4 and 5 find one only at some T0 phases, which proves timing matters.
   - Hole 1 needs a clear of the pit.
   - Hole 3 needs the loop at ≥ LOOP_V.
4. **Windmill:** the measured shut fraction is 0.47 ± 0.01 over a 6 s sweep, a ball at the plane while shut always comes back, and while open always passes.
5. **Lift doors:** the gap curve matches the cycle; a pass needs `g ≥ MIN_GAP` and the offset rule.
6. **Chair:** contact reflects relative to the chair and adds its velocity, and nothing ever rests in the chair's band.
7. **Loop:** just under LOOP_V comes back (`loopfail`), just over passes, and the exit speed is `√(s² − COST)`.
8. **Ramp / pit:** short lands in the pit (`PIT`) and stops within 0.2; a clear lands past v 9.4; too slow rolls back. The pit's power cap is applied server-side.
9. **Cup:** under V_CAPTURE over the cup → IN; fast and central → lip out; fast and on the edge → horseshoe.
10. **No-rest zones:** the rest point is moved out for the tunnel, the blades, the channel, the doors and the chair band.
11. **Power:** the ping-pong at 0, PERIOD/2 and PERIOD; FORCED error grows only above 0.88; a tap is no stroke.
12. **Hold check:** the client's `held` is taken only within HOLD_SLACK of the server's own gap.
13. **Score words** for every (strokes, par) pair, including the cap → TAKE THE MULLIGAN.
14. **Preview:** the first hit + one bounce stub, and it agrees with `simulate`'s first rail event for a slow stroke.
15. **Payload:** `pts` stays under 600 samples at the worst case.

*Studio e2e (BS_Debug hooks; Studio data is read-only):*

16. TAKE A PUTTER: the putter is in the hotbar, the ball is on tee 1, `BSGolfOn`.
17. Address → stroke → FX `GOLF_STROKE` to all, the ball is hidden then shown at `rest`, the stroke counts.
18. Hole out → the callout, the card cell, the ball on the next tee after 2 s.
19. The cap → the mulligan, scored par + 3.
20. QUIT / leaving / idle → the ball and putter are gone, nothing is posted.
21. A respawn mid-roll keeps the round.
22. PlayerRemoving cleans up.
23. Two golfers at once keep separate state.
24. A stroke during a roll is ignored, a stroke from 6 studs is refused, and someone else's ball is refused.
25. Luck: a hole in one gives once, decays, pays only in TRADING, and is behind ENABLED.
26. The board attributes update on a round and reset at PREP.
27. The build: every physics wall is within 0.02 of its rail mesh's inner face, the felt top is 0.2, the windmill's lowest tip is y 0.3 at the tunnel, the door gap is 1.4, and the chair base radius matches.
28. Clearances, measured at runtime:
    - the vending machine's fall leaves 3.9 to the course;
    - `ArrestStaging:_route` has no point inside the course box;
    - SetPieces' nav grid and HR patch never pick it;
    - THE BRIEFCASE's floor spot (`OfficeGames:_caseOnFloor`) never lands on the felt. If it does, add the course box to its exclusions.

*Other suites:* RemoteFuzz (GOLF garbage: NaN/inf aim, string held, a huge `at`), Hotbar (the putter counts in the cap and comes back after a respawn), Hoop + Putt (the ShotMeter additions changed nothing there), World, Config.

*GuiDump:* the scorecard and the callouts at 1393×841 and 844×390. Every label must TextFit, be at least 11 real px, and be clear of the hotbar, phone, jump button and PUTT key.

### Phase C: Studio (agent C, after A's upload; it can start with B's Parts fallback)
1. Import `_BrokeStreet_Golf` with `assets/import_props.luau` into `ServerStorage.PropLibrary`, then run `tools/build_golf.luau` in **Edit** to look. Nothing by hand: the course is built at boot.
2. **Measure, don't eyeball** (the house rule):
   - the felt and rail positions against the GolfCourse walls;
   - the windmill hub axis and the lowest blade tip;
   - the door travel;
   - the loop ring radius against `LOOP` data;
   - the putter's `PTR_HeadCentre` against the ball at address on NPC_Pitchman and on a catalogue body (the feet within 0.02 of the floor, the head within 0.15 of the ball).
3. **Clearance checks** from §1.2 at runtime (test 28), plus a look at THE SHAKE falling with the course built.
4. **Play** (BROKER solo run, read-only data) with `BS_GolfProbe`, because Studio input may not reach the game, as on 10-15:
   - a full round;
   - each obstacle's pass and fail;
   - a hole in one with luck while TRADING;
   - the cap, a quit, a respawn, a second client watching the same roll and poses.
5. **Screens:** GuiDump + `tools/guirender.py` for the scorecard / callouts on desktop and phone. Edit-mode `screen_capture` of each hole (Edit + camera only, one at a time, and reset the camera after).
6. The full suite, and the `[Golf]` log lines.
7. Write `docs/MINIGOLF_BUILT_2026-10-xx.md` and a HANDOFF section. Do not publish: the publish hold still applies, and then it is one file to both places.

**Order:** A and B start together. C step 1 waits for A, and C steps 2–6 wait for B. B's Parts fallback means C can do the clearance checks and the play pass before the meshes land.

---

## 8. For her (when it is built)
- Play a round on your own and with a friend. Is par 12 right, are the windmill and the doors too strict (47% and about 50% shut), and is the chair fair?
- Feel the power: `METER.PERIOD` 2.2 s up and back. Is it too fast for a phone?
- Look at the putting animation from a friend's screen as well. The back-swing follows the meter.
- The sounds start silent: the tap, cup, rail, blade click, lift ding, loop whoosh, shredder rustle, chair squeak and flag. We will go through them one at a time.
- The copy, for example "FIVE HOLES. THE OTHER FOUR ARE WITH LEGAL." and "THE WINDMILL HAS A MEETING". Keep or change.
