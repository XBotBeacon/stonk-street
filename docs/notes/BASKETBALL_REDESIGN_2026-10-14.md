# Basketball redesign — 2026-10-14

Research + design only. No code was changed. Owner: the current hoop "doesn't even work as intended... it's awful". Brief: copy the feel of Basketball Zero and other Roblox basketball games; keep the luck reward.

---

## 1. What the popular Roblox basketball games do

Honest caveat first: no game publishes its shot code, and the fan wikis for Basketball Zero, RB World 4 and Hoops Life are thin or are SEO spam. I found **nothing reliable on Hoops Life**. What follows is what several independent sources agree on, plus what DevForum developers say they built.

### Controls
- **Basketball Zero**: on PC you **hold left click to shoot; a quick tap is a pump fake**. Right click passes, Q dribbles, Space dunks or lays up near the rim (and blocks on defence). On controller the shot is on the right trigger. Mobile uses on-screen buttons. Styles (gacha abilities) change shot types, e.g. a "Sniper" build for long range. Sources: basketballzero.fun how-to-play, newgame.co.jp guide, Pocket Tactics.
- **Practical Basketball**: **hold E, release at the green part of the meter**; release at the top of the jump. Near the rim, moving + E gives an automatic layup; Space while sprinting dunks. Its mobile layout has **one large SHOOT button bottom-right**: hold and release for a jumper, hold while driving for an automatic layup, a quick tap for a pump fake. There is a setting for the meter colour, and experienced players switch the meter off and time from the release animation. Sources: allthings.how, practical-basketball-wiki mobile controls, practical-basketball.wiki how-to-green.
- **Basketball Legends**: hold the shoot key (E) and **release when the bar peaks**. Cheat-script listings say a perfect release is a hold of about 0.28 s, so the window is a fixed, learnable hold time. Sources: mobilegaminghub, mejoress, ScriptBlox listing (used only as evidence of the timing).
- **Hoopz** (an older game): an explicit **power gauge** that you raise and lower with the bumpers, then R2 to shoot. This is the "you pick the power" model, which is the one we have now. Every newer game moved away from it. Source: newgame.co.jp Hoopz guide.
- **RB World 4**: guides only say that shot timing matters. I found no details.

### How the shot is decided (the DevForum consensus)
- **Make or miss is a number, not a physics accident.** Release timing (and distance, contest and rating) becomes a 0–1 quality, then a percentage, then one roll. One worked example clamps the chance to 1–90 % and rolls `math.random()` against it. Source: DevForum "Make or miss percentage".
- **Miss by moving the target, then throw at that target.** Bad timing offsets the end point left/right or short/long of the rim, and the ball is solved to land exactly there: `v0 = (target − start − ½·g·t²) / t` with a chosen flight time t. Sources: DevForum "Basketball offset system" (made the offset smaller, 10 → 5 studs, to feel right) and "Modeling a projectile's motion" (EgoMoose; the basketball example uses t = 1 s).
- **Script the flight for consistency.** Developers chasing reliable shots replace "set a velocity and hope" with a **Bezier/parabola stepped per frame**, and they script the fall into the hoop and the rebound too. One reply warns that **mixing scripted motion with physics produces the pause/hand-off glitch**. Source: DevForum "Alternative ways to simulating projectile motion".
- **Physics balls stutter on Roblox.** Handing network ownership from player to server freezes the ball briefly, and setting CFrame from the server every frame is choppy. Flight time is often `0.5 + distance/65` s. Source: DevForum "How to make basketball shooting smoother?".
- **Server decides, clients animate.** The server reads the player's real position, computes the outcome and broadcasts it. Clients play the tween/arc locally, because server-run tweens look choppy. Sources: DevForum threads on shooting systems and on server tweens (listed below).

### Feedback
- A **green window** on the meter, a **colour flash on release** ("green" is a perfect release), sometimes a landing effect, and a configurable meter colour (Practical Basketball). The release is tied to a **jump-shot animation**: you let go at its apex.
- Layups and dunks near the rim are automatic, high-percentage finishes with no meter skill.
- Everyone in these games uses one SHOOT button on mobile. **None of them make you aim with the camera.** The shot goes to the rim; timing is the skill.

---

## 2. Our current implementation

Files: `src/client/HoopShot.client.luau` (1033 lines), `src/server/Services/Interactables.luau` §4 (`_openHoop`, `_setupHoop`, `_hoop`, `_spawnBall`, `_pickUpBall`, `_stepHoops`, `_hoopLuck`, `_score`), `src/shared/InteractDefs.luau` (`hoopPower`, `hoopDirection`, `hoopTier`), `Config.INTERACT.HOOP` (Config.luau ~l.885), `src/server/Dev/Tests/Hoop.luau`, `Fortune:addLuck` (wired in Main.server.luau ~l.177).

### How it works now
- **Getting a ball**: the prompt "TAKE A BALL" at the hoop (12 studs) gives a `BBH_Basketball` Tool. A loose ball has "PICK UP" (8 studs). There are at most 4 live balls on the whole server, and the oldest one is deleted when a fifth is thrown.
- **Charge**: hold (Tool.Activated/Deactivated; on touch a SHOOT key). A meter **ping-pongs** 0→1→0 every 1.1 s and maps linearly to launch speed **24..90**. A release under 0.14 s is a "tap" at the fixed speed 46. The meter has one grey tick (the tap's power) and **no target zone**. The fill is a single colour.
- **Aim**: **the camera's LookVector**, plus `ARC_LIFT` 0.55 added to Y, with the pitch clamped to −0.2..0.95. There is no auto-aim. The client draws 26 dots along the **first 60 %** of the predicted arc.
- **Flight**: **real physics**. The server destroys the tool, spawns an unanchored server-owned ball at `handle + dir*1.2` with velocity `dir*speed` and random spin. The rim's collision is replaced by 8 invisible 0.15-stud cubes. The net and the rim mesh don't collide.
- **Make**: in `_stepHoops` (Heartbeat), the ball's centre must cross the rim's Y going down within **0.55 studs** of the rim centre (the rim is 1.80 wide, the ball 0.84).
- **On a make**: `_score` bumps the streak and measures the horizontal distance from the feet at release. The tier comes from `TIERS`, and `_hoopLuck` grants `20 + 2.5/stud past 8`, capped at 120 s, halved per lucky make in the last 90 s, while TRADING only. `Fortune:addLuck` keeps the longer window. A `HOOP_SCORE` packet carries the sampled real path.
- **Replay/stamp**: for the shooter of any make ≥ 8 studs, the camera is taken (CameraBeat, Scriptable) for 1.0–1.8 s plus 0.35 s. A ghost ball replays the sampled path in slow motion from the side, then a stamp shows "THREE-POINTER / 21 STUDS / + LUCK 52s". Everyone gets floor tape, particles, a net kick, confetti and a ping. Others get a toast.
- **On a miss**: **nothing**. The ball rolls around on the floor for 25 s until someone picks it up.

### What is broken or bad-feeling, and why (from the code)
1. **Hitting the basket is a ±10 ms coin flip.** At gravity 196.2 I computed, for 12–35 studs and 29–40° launch angles, how much landing depth changes per unit of speed (≈0.7–0.9 studs per speed unit). The ball must land within ±0.48 studs, so speed must be right within ±0.55–0.7. The meter sweeps 60 speed units per second (66 over 1.1 s), so **the release window is about ±10 ms: less than one frame at 60 fps.** Human timing is ±30–50 ms at best, and Roblox input jitter adds more. Makes are luck, and practice can't help.
2. **The "right" meter position moves every time you move the camera.** The launch angle comes from camera pitch (+0.55 lift), and power is a separate axis. The correct power for a spot changes with how high you look. So no fixed green zone can exist in this design, and the meter can't show one. That is why the meter has no target and no PERFECT.
3. **A sighted shot misses sideways by construction.** The direction is the camera's look, but the ball starts at the **hand** (`handle.Position + d*1.2`), which is offset ~1–1.5 studs from the camera's sight line. A shot lined up through the screen centre flies parallel to that line and passes the rim **about a stud to the side**, well outside the 0.48 tolerance. (This is likely, not measured; it depends on shift-lock and the character's facing.)
4. **The aim preview hides the end of the shot.** `PREVIEW_SHARE` 0.6 draws only the first 60 % of the arc, and the raycast ignores the rim colliders (`CanQuery=false`). So the player never sees whether the arc reaches the rim, and can't learn from the dots.
5. **Physics makes it unreliable and laggy.** The ball is server-owned, so the shooter sees it appear a round-trip late and away from their hand. Replication jitter makes the flight hitch. The 8-cube rim and random spin give arbitrary rattles. The office has desks, walls and a ceiling: a 45° shot at 90 power peaks ~10 studs above the hand, and a hit there ends the shot. The make test samples at Heartbeat, ~1 stud per frame at these speeds.
6. **No miss feedback.** The only effect is `HOOP_SCORE`. A miss makes no clank, no "LATE", no "AIRBALL", and no reason. The player can't tell whether they were early or late, short or long.
7. **The ball doesn't come back.** After every shot you walk to the ball (it may have rolled under a desk) or back to the hoop to "TAKE A BALL". On the 20–40-stud shots that pay luck, that is a 20–40-stud walk per attempt. With the server cap of 4, your ball can be **deleted** when others shoot.
8. **The camera fights the player.** Every make ≥ 8 studs takes the camera for up to ~2.2 s into a Scriptable side shot. That is cinematic once and in the way on the third make in a row.
9. **The swish is silent.** `Config.SOUNDS.HOOP_SWISH` has `id = 0` ("TODO(audio)"), so a make's swish plays nothing. The stamp sound is a borrowed QUOTA_MET clip.
10. **Mobile is awkward.** Aiming requires dragging the camera with one thumb while holding SHOOT with the other. A tap on the world also fires a weak "tap" shot (speed 46 reaches only ~11 studs), which is easy to trigger by accident.
11. **There is no shooting motion.** The Tool vanishes and a ball appears. No jump, no ball over the head, and the character doesn't turn to the hoop.
12. **The tests can't see any of this.** `Dev/Tests/Hoop.luau` drives `_score` directly with "no physics". The luck policy is well covered, but no test ever checks that a well-timed shot goes in.

The good parts to keep: the luck policy (`_hoopLuck` + `Fortune:addLuck`), the distance tiers and labels, the stamp, the toast, the floor tape, the net kick, the streak board, the server-side distance measurement from the feet, and the open-rim fix.

---

## 3. Proposed redesign: scripted shot, timed release, server roll

One sentence: **hold to raise the meter, release in the green; the server rolls the outcome from release quality and distance; every client flies the same scripted arc to the rim (swish / rim-in / rim-out / airball); the ball comes back to your hands; luck unchanged.**

### 3.1 Input (PC, gamepad, mobile)
- With the ball in hand: **hold** left click / R2 / the existing **SHOOT key** (mobile). Release to shoot. Releases under `TAP_TIME` do nothing (no accidental shots, and room for a pump fake later). Tool.Activated taps on the world are ignored on touch; only the SHOOT key shoots.
- **No camera aim.** The shot always goes to the nearest hoop's rim within `MAX_RANGE`, if the server has line of sight from chest to rim (a raycast that excludes characters). Otherwise the hint says "NO LOOK AT THE RIM" / "TOO FAR". The character snaps to face the rim on press (`AutoRotate` off for the shot, the root's CFrame turned on the client).
- **Motion**: on press, the ball moves over the head (Tool.Grip tween, about 0.12 s). On release the character hops (`Humanoid:ChangeState(Jumping)`), the ball leaves at the top, and the tool hides. The `WINDUP` of 0.18 s between release and ball-leaves-hand **hides the server round-trip**.

### 3.2 The meter
- It **fills once**, 0→1 over `METER_TIME` (0.85 s). There is no ping-pong. At full it holds for `OVERHOLD` (0.25 s), then auto-releases as a late brick.
- A **green band** is drawn on the meter, centred at `GREEN_AT` (0.80), with half-width `greenHalf(dist)` in seconds. It **shrinks with distance**, from ±75 ms at layup range to ±30 ms from 40 studs. A white "good" band (×`GOOD_MULT`) sits around it. The band is computed from the player's current distance, so it visibly narrows as you step back. That is the "longer shot, more luck, harder" contract made readable.
- On release the cursor freezes and the meter flashes: **green + "PERFECT"** inside the green band; white **"GOOD"** inside the good band; grey **"EARLY"/"LATE"** outside. (Gold stays rare, per the UI-taste note: green for perfect, no gold.) Following the see-before-build rule: mock the meter in HTML, screenshot, get her yes, then port.

### 3.3 Server decision (authoritative)
- The client sends `act="charge"` on press and `act="shoot", held=seconds` on release. The server times the gap between the two remotes itself and accepts the client's `held` only if it is within `HOLD_SLACK` of that (else it uses its own). Then:
  - `err = |held − GREEN_AT*METER_TIME|`, `dist` = horizontal feet→rim (same as now), `half = greenHalf(dist)`.
  - `err ≤ half` → PERFECT: make with `PERFECT_MAKE` (1.0) → **SWISH**.
  - `err ≤ half*GOOD_MULT` → GOOD: make chance lerps `GOOD_MAKE_NEAR`→`GOOD_MAKE_FAR` by distance → **RIM_IN** on a make, **RIM_OUT** on a miss.
  - Otherwise make chance is `BAD_MAKE` (tiny) → otherwise **RIM_OUT**. **AIRBALL** if `err > AIRBALL_ERR` or overheld.
  - Early misses go short (front rim / short airball); late misses go long (back rim / off the board).
- The rolls use a server `Random`. Put this logic in a **pure function** `InteractDefs.hoopOutcome(held, dist, roll)` so tests can drive it.
- The server broadcasts `FX.HOOP_SHOT { who, slot, from, rim, outcome, side, seed, flight, t0 }` to everyone. On a make, the server calls `_score` **when the scripted flight lands** (`task.delay(WINDUP + flight)`) with a ball record `{throwerName, origin, born}`. `_hoopLuck` and `Fortune:addLuck` are untouched, so the luck reward is the same numbers as today.
- The server then **re-gives the Tool** to the shooter after `WINDUP + flight + tail + RETURN_TIME`. If the shooter has walked further than `RETURN_MAX_DIST` or left, it returns nothing (the rack still dispenses). No physics balls are spawned at all. `HOOP_BALL` pickup and the 4-ball cap become dead code (keep them for a session, then delete).

### 3.4 Client flight (everyone, local anchored ball)
- A **parabola from hand to the outcome's end point**. Apex is `APEX_BASE + APEX_PER_STUD*dist` above the higher of hand and rim, clamped to `APEX_MAX`, and clamped by a single upward raycast at the mid-point minus `CEILING_CLEAR`. Flight time is `FLIGHT_BASE + FLIGHT_PER_STUD*dist`, clamped to `FLIGHT_MAX`. Sample it with `t`; no physics.
- Outcome tails, each its own little scripted arc:
  - **SWISH**: straight through the centre, drops `SWISH_DROP_T`, net kick, swish sound.
  - **RIM_IN**: lands on the front/back lip, pops up `RIM_POP` studs, drops through the centre. Clank, then swish.
  - **RIM_OUT**: hits the lip and kicks `RIM_OUT_KICK` studs away from the hoop (side from `seed`), then 2 floor bounces. Clank.
  - **AIRBALL**: the end point is `AIRBALL_SHORT` short (early) or long/wide (late), with 2 floor bounces. "AIRBALL" text for the shooter.
- **RETURN**: from where the ball stopped, a pass arc back to the shooter's hand over `RETURN_TIME`. Then the Tool reappears (server). Shot to shot is under 3 s, so the loop is shoot → watch → shoot again.
- **Camera**: never taken for ordinary shots. A small FOV punch (−4 over 0.2 s) on PERFECT. Keep the slow side replay only for `REPLAY_MIN_DIST` (28 studs: DEEP THREE and HALF-COURT), at most once per `REPLAY_COOLDOWN`. It replays the scripted arc, which is now the truth. The stamp, floor tape, toast and streak board stay as they are.
- **Sound** (per the sound-feedback rule: implement with trims, then ask her): `HOOP_SWISH` (currently id 0, silent), new `HOOP_CLANK`, `HOOP_PERFECT` (release tick), `HOOP_BOUNCE`. Unknown clips go on the dev soundboard first. No regulated-content uploads are involved.

### 3.5 Config to append (ConfigLate.luau, at the end of the function body, before the final `end`)
```lua
-- 2026-10-14 BASKETBALL REDESIGN (docs/notes/BASKETBALL_REDESIGN_2026-10-14.md):
-- a timed release, a server roll, a scripted arc. The old power/aim keys
-- (SHOT_MIN/MAX_POWER, ARC_LIFT, PREVIEW_*) go unused; LUCK_* and TIERS
-- are unchanged and still read from Config.INTERACT.HOOP.
Config.INTERACT.HOOP.SHOT = {
	-- the meter
	METER_TIME      = 0.85,  -- s, empty -> full (fills once; no ping-pong)
	OVERHOLD        = 0.25,  -- s held at full before it auto-releases as a late brick
	TAP_TIME        = 0.12,  -- s, a release quicker than this is no shot
	GREEN_AT        = 0.80,  -- the green band's centre, as a fraction of the meter (0.68 s)
	GREEN_HALF_NEAR = 0.075, -- s, half-width of green at NEAR_DIST (a 150 ms window)
	GREEN_HALF_FAR  = 0.030, -- s, half-width of green at FAR_DIST (60 ms, ~4 frames)
	GOOD_MULT       = 2.5,   -- the white "good" band = green half-width x this
	NEAR_DIST       = 8,     -- studs (= LUCK_MIN_DIST): the window starts shrinking here
	FAR_DIST        = 40,    -- studs: the window stops shrinking here
	MAX_RANGE       = 48,    -- studs, feet -> rim horizontally; past this, no shot

	-- the roll (server)
	PERFECT_MAKE    = 1.00,  -- green always goes in (swish)
	GOOD_MAKE_NEAR  = 0.70,  -- good release at NEAR_DIST (rim-in, else rim-out)
	GOOD_MAKE_FAR   = 0.20,  -- good release at FAR_DIST
	BAD_MAKE        = 0.04,  -- outside good: the lucky rattle
	AIRBALL_ERR     = 0.30,  -- s off the green centre (or overheld) -> airball
	HOLD_SLACK      = 0.20,  -- s, client hold vs server-timed remotes before the server's own wins

	-- the flight (every client, scripted)
	WINDUP          = 0.18,  -- s, release -> ball leaves the hand (the hop; hides the round-trip)
	FLIGHT_BASE     = 0.55,  -- s
	FLIGHT_PER_STUD = 0.022, -- s per horizontal stud (20 studs = 0.99 s)
	FLIGHT_MAX      = 1.40,  -- s
	APEX_BASE       = 3.0,   -- studs above the higher of hand and rim
	APEX_PER_STUD   = 0.18,
	APEX_MAX        = 9.0,   -- studs; also clamped by a ceiling raycast
	CEILING_CLEAR   = 1.2,   -- studs kept under whatever the apex raycast hits
	SWISH_DROP_T    = 0.22,  -- s, through the net
	RIM_POP         = 0.6,   -- studs, a rim-in's hop on the lip
	RIM_POP_T       = 0.28,  -- s
	RIM_OUT_KICK    = 3.0,   -- studs, a rim-out bounces this far away
	RIM_OUT_T       = 0.45,  -- s
	AIRBALL_SHORT   = 2.5,   -- studs short (early) / long (late) of the rim
	BOUNCES         = 2,     -- floor bounces after a miss
	BOUNCE_T        = 0.30,  -- s for the first bounce; each next one x0.6

	-- the return
	RETURN_TIME     = 0.60,  -- s, the pass back to the shooter's hands
	RETURN_APEX     = 2.5,   -- studs
	RETURN_MAX_DIST = 60,    -- studs; further than this and the ball is not returned

	-- the camera
	REPLAY_MIN_DIST = 28,    -- studs: slow replay only for DEEP THREE and HALF-COURT
	REPLAY_COOLDOWN = 20,    -- s between replays for one player
	PERFECT_FOV     = 4,     -- degrees of FOV punch on a PERFECT release
}
```
`greenHalf(dist) = lerp(GREEN_HALF_NEAR, GREEN_HALF_FAR, clamp((dist − NEAR_DIST)/(FAR_DIST − NEAR_DIST), 0, 1))`.

Sanity check of the feel: from 21 studs the green is ±56 ms, which skilled players can hit and newcomers will miss sometimes. Makes there are 100 % perfect, or ~49 % good. A spammed corner three still decays through `LUCK_DECAY`, so the economy is no looser than today. Luck itself is unchanged.

### 3.6 Build order (one session)
1. `InteractDefs`: `hoopGreenHalf(dist)`, `hoopOutcome(held, dist, roll) -> outcome, side`, `hoopArc(from, rim, outcome, seed) -> sampler`. These are pure functions.
2. Tests in `Dev/Tests/Hoop.luau`:
   - perfect at 8/21/40 studs is always a make;
   - the green half-width is monotonically non-increasing with distance;
   - err > AIRBALL_ERR gives AIRBALL; early misses go short and late misses go long;
   - the arc's end point is the rim centre for SWISH/RIM_IN and the apex stays ≤ APEX_MAX;
   - out of range or no line of sight is refused;
   - the existing luck tests pass unchanged.
3. Server `_hoop`: `charge`/`shoot` acts, the line-of-sight and range check, the roll, `FX.HOOP_SHOT`, a delayed `_score`, the delayed tool re-give. Remove `_spawnBall` from the shot path.
4. Client `HoopShot`: the new meter (HTML mock → her yes → port), the grip/hop/face-rim, the local arc + tails + return for everyone. Re-point the replay at the scripted arc behind `REPLAY_MIN_DIST`. Trim the tap-on-world path for touch.
5. Sounds: wire trims; ask her about each clip.
6. Verify by measuring, not screenshots: log `held`, `err`, `half` and `outcome` per shot in a Studio playtest (read-only live data, per the studio/live note). Then publish to both places when the publish hold lifts.

---

## Sources
- Basketball Zero controls: https://basketballzero.fun/guide/how-to-play
- Basketball Zero controls (hold LMB to shoot, tap to pump fake): https://newgame.co.jp/metaverse/en/roblox/130739873848552/basketball-zero/guide/
- Basketball Zero styles: https://www.pockettactics.com/basketball-zero-styles
- Basketball Zero mechanics wiki (403 to fetch; listed for reference): https://bloxinformer.com/wikis/basketball-zero/game-mechanics/
- Practical Basketball controls and meter: https://allthings.how/practical-basketball-on-roblox-beginner-guide-to-controls-and-scoring/
- Practical Basketball mobile layout (one big SHOOT button bottom-right): https://practical-basketball-wiki.wiki/en/controls/mobile-controls/
- Practical Basketball "how to green": https://practical-basketball.wiki/guides/how-to-green/
- Basketball Legends shooting: https://mobilegaminghub.com/how-to-shoot-better-in-basketball-legends-roblox/
- Basketball Legends controls: https://www.mejoress.com/basketball-legends-roblox-controls/
- Basketball Legends hold-time evidence (cheat listing, cited only for the ~0.28 s window): https://scriptblox.com/script/Basketball-Legends-Script-Auto-Perfect-and-green-Shots-42805
- Hoopz controls (power gauge on bumpers): https://newgame.co.jp/metaverse/en/roblox/6229116934/hoopz/
- RB World 4 overview: https://allroblox.com/en/game/rb-world-4/
- DevForum, Basketball offset system: https://devforum.roblox.com/t/basketball-offset-system/1261438
- DevForum, Make or miss percentage: https://devforum.roblox.com/t/make-or-miss-percentage/1274841
- DevForum, Percentage addon: https://devforum.roblox.com/t/percentage-addon/1727142
- DevForum, Modeling a projectile's motion (EgoMoose): https://devforum.roblox.com/t/modeling-a-projectiles-motion/176677
- DevForum, Alternative ways to simulating projectile motion: https://devforum.roblox.com/t/alternative-ways-to-simulating-projectile-motion/3933282
- DevForum, How to make basketball shooting smoother?: https://devforum.roblox.com/t/how-to-make-basketball-shooting-smoother/3632792
- DevForum, basketball shooting system help: https://devforum.roblox.com/t/i-need-help-with-my-basketball-shooting-system/651826
- DevForum, making a ball travel to the hoop: https://devforum.roblox.com/t/how-do-i-make-a-basketball-travel-towards-the-hoop/1784568
- DevForum, server tweens on clients: https://devforum.roblox.com/t/struggling-to-make-players-play-a-server-created-tween/3158989
