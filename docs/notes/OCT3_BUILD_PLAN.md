# THE OCTOBER 3 BUILD — plan and shared rules

> **2026-10-05 — CONFIG IS SPLIT.** Config.luau passed Studio's 200,000-byte
> script limit. Everything from "OCT3 LANE A" onward now lives in
> `src/shared/ConfigLate.luau` (a function applied at the same spot). **Append new
> blocks at the END of ConfigLate's function body, before its final `end`** —
> not in Config.luau. Same append-only rule, same `Config.X = …` style.


The owner approved 21 events on 2026-10-03 and left. Nobody will answer
questions. Make sensible calls, write them down in docs/notes/ISSUES.md, keep going.
Publishing is ON HOLD — never publish anything.

## Why it is split this way

Seven workers run at once. Code can be written in parallel; Studio cannot
(one Broke Street window, one playtest at a time). So:

- **Every lane owns NEW files.** Its events live in its own module(s), installed
  into the host service by a short guarded `pcall` block (the pattern at the end
  of `Services/SetPieces.luau` that installs `SetPiecesMemes`). If one lane's
  module breaks, the game and every other lane still boot.
- **Shared files get small, appended, labelled edits only:** `Config.luau`
  (a block headed `-- OCT3 LANE <X>` immediately before the final `return Config`),
  `Main.server.luau` wiring, `DevPanel.luau` actions, host-service install hooks.
  **Re-read the file immediately before every edit** — six other workers edit
  the same files. If an Edit fails because the file changed, re-read and redo it.
  Never reformat or reorder anything you did not write.
- **Studio is a lock.** See "Studio" below.

## Lanes

| lane | events | files it owns (suggested names) |
|---|---|---|
| **V** verify | test + fix the untested 2026-10-02 work (11 meme events, the Robux shop) | fixes in those files |
| **A** bodies | RAGDOLL, THE CRAWL, BULLET TIME, THE SNEEZE | `Services/Bodies.luau`, `client/Bodies.client.luau`, `Dev/Tests/Bodies.luau` |
| **B** mechanics | GG FRICKING EZ, BOSS FIGHT, IT'S ME IT'S VERA, THE CHEST THUMP | `Services/Mechanics.luau`, client + UI modules, `Dev/Tests/Mechanics.luau` |
| **C1** office I | GRR MONDAYS, ANOTHER MANGO, REPLY ALL | `Services/OfficeComedy.luau` (+client), `Dev/Tests/OfficeComedy.luau` |
| **C2** office II | FIRE DRILL, THE HR MEETING, THE ELEVATOR | `Services/OfficeDrills.luau` (+client), `Dev/Tests/OfficeDrills.luau` |
| **D1** flex I | THE SNAP, THE MONEY BELT, THE PUMP | `Services/StuntsFlex.luau` (+client), `Dev/Tests/StuntsFlex.luau` |
| **D2** flex II | THE MONEY PILE, THE BURN, THE ASSEMBLE SHOT, THE GROUP PHOTO | `Services/Spectacle.luau` (+client), `Dev/Tests/Spectacle.luau` |

## The events (what the owner approved — build exactly the spirit of these)

Sources for the memes: `docs/notes/MEMES_2026_09.md` and this conversation's research.
No real people, actors, logos, brands, quotes read out at length, or copyrighted
audio. A meme becomes a SITUATION in the office.

**A — bodies (slapstick; Roblox players love ragdolls)**
- **RAGDOLL** — when a player is liquidated, their character goes limp and
  slides out of the chair onto the floor (real ragdoll: disable Motor6D /
  AnimationConstraints → BallSocketConstraints, restore after). Two interns drag
  them to the lift by the ankles; they can still trade from the floor. Restore
  fully afterwards. Other lanes may call `Bodies:ragdoll(player, seconds)`.
- **THE CRAWL** (Wolf of Wall Street's lemmon crawl, made PG-13) — the vending
  machine sometimes sells an "expired energy drink" (labelled 2019). Whoever
  drinks it has their legs lock for ~30 s: they can only crawl (low, slow, crawl
  animation/pose) to their terminal. Teammates can pick them up and carry them.
- **BULLET TIME** (The Matrix) — on liquidation, the camera does a slow-motion
  orbit around the player while their red loss numbers fly past like bullets.
  They do not dodge. Then RAGDOLL takes over.
- **THE SNEEZE** — NOT an announcement. Someone sneezes (an NPC or a random
  player's character jerks forward) and papers, cash, cups, pens, the loose desk
  props near them BLOW all over the place with real physics, then are tidied
  back at the bell. A sneeze SOUND plays from `Config.SOUNDS.SNEEZE_ID` — the
  owner will supply the id; leave it 0 and play nothing when 0. When she gives
  it, verify it with `ContentProvider:PreloadAsync` + `TimeLength > 0`.

**B — mechanics (people press the button anyway — the TEXT FROM A spirit)**
- **GG FRICKING EZ** — after a player closes a big win, a SAY IT button appears.
  If pressed: everyone gets "[NAME] SAID GG FRICKING EZ" / "Somebody told him not
  to say that." Their next position is jinxed for ~20 s: 70% it drops hard; if it
  survives, a gold "EZ" crown on their head for the day. The bull nudges the odds
  (bull = luck).
- **BOSS FIGHT** — on a margin call, a boss-fight health bar slams onto that
  player's screen: "MARGIN CALL" with HP = their real deficit; closing positions /
  adding margin "damages" it with hit numbers. Beating it: "MARGIN CALL HAS BEEN
  DEFEATED" / "It will be back." Reuse the real terminal / HUD components.
- **IT'S ME, IT'S VERA** (the "It's Me, It's Verity" Minecraft-horror memes;
  original character, not Verity) — the firm installs a smiley yellow trading
  assistant in the corner of every terminal. Its tips start helpful ("Consider
  taking profit"), get worse ("Consider 100x"), then its face goes wrong and it
  says its name. Following a tip is a two-sided gamble like TEXT FROM A.
- **THE CHEST THUMP** (Wolf of Wall Street's lunch; PG-13 — the hum and the
  thump only) — the mentor NPC starts the thump-hum at lunch; every player gets a
  beat prompt; if enough of the floor keeps the beat, a short "nobody can miss"
  window. There is already a fortune row "THE FLOOR IS CHANTING" — build on it,
  do not duplicate. `Config.ROBUX` PASS_CHANT ("The chest-thump, the hum, and two
  more") is unsellable because its emotes are not built: build the chest-thump
  and the hum as emotes plus two more in the same spirit, gate them on the pass,
  and set its `Config.PURCHASES.DELIVERS` flag true ONLY if all four exist.

**C1 — office comedy I**
- **GRR MONDAYS** (Ted 2's #GrrMondays, made PG-13) — on a run's FIRST day only,
  the office printer explodes toner over one player: their character goes black
  head to toe for the day (restored at run end). A coworker NPC photographs them;
  the wall TV shows their face, covered, captioned #GRRMONDAYS. No banner — the
  TV is the punchline.
- **ANOTHER MANGO** (the "Can I get another mango?" clip — ironic pretty-people
  overhype) — the best-looking intern sits at a desk and fails to cut a mango,
  politely asks for another, and the entire floor of NPCs collapses laughing,
  holding their stomachs, far too long. Nothing about it is funny; that is the
  joke. Natural, no banner.
- **REPLY ALL** — an "email" pops up on EVERY player's terminal as if one player
  accidentally replied-all. Use SCRIPTED embarrassing lines only (never real chat
  text — re-broadcasting user text needs filtering and is a moderation risk).
  e.g. "Re: Q3 — sent from the bathroom", "can someone tell me what a short is".

**C2 — office comedy II**
- **FIRE DRILL** — the alarm strobes mid-trading; everyone must evacuate to the
  lift. Anyone who stays at their terminal is picked up and carried out by a
  firefighter NPC while still typing. Natural: strobes + the NPC, minimal text.
- **THE HR MEETING** — one player is walked into a glass-walled room; everyone
  can see in, nobody can hear. The HR NPC gestures broadly for ~20 s and hands
  them a sticker. Afterwards a small "IT WENT WELL." No big banner.
- **THE ELEVATOR** — the boss rides the lift with one player: ~10 s of total
  silence, the camera holds on the awkward moment, then "Good talk."

**D1 — flex I (LARP stunts, Cash, elite light-show treatment where it fits;
reuse `Stunts:_lightShow` + the client wash rows)**
- **THE SNAP** (the cologne-ad finger snap memes, no brand) — you rise up from
  behind your desk on a platform in a storm (sprinkler rain + lightning flashes),
  snap, and your outfit changes; snap, again: three suits then a gold one. The
  interns film it on their phones. "The storm was rented."
- **THE MONEY BELT** (Wolf of Wall Street's Swiss smuggling) — an intern waddles
  in mummified in prop cash and peels it off at your desk one stack at a time;
  every stack says PROP. "THE DEPOSIT HAS ARRIVED" / "Switzerland was closed."
- **THE PUMP** (gym pump × pump-and-dump) — a gym-bro NPC drags a player into
  push-ups at their desk; their arms inflate. A ticker named after the player
  rallies at the same time; the longer it holds the bigger the arms. When it
  dumps, the arms deflate with a sad hiss. You are trading your own bicep.

**D2 — spectacle**
- **THE MONEY PILE** (Breaking Bad) — a forklift dumps prop cash in the break
  room and an NPC sits on top staring at it. Its size is the firm's REAL bank:
  a bad day is a sad little stack. Natural, no banner.
- **THE BURN** (The Dark Knight) — LARP stunt: you set a pile of PROP money on
  fire on the roof; the fire department arrives anyway.
- **THE ASSEMBLE SHOT** — when the whole team is in profit at once, the camera
  does a hero orbit around everyone standing together, ties blowing in wind… and
  it lands just as the market dips. Natural, no banner.
- **THE GROUP PHOTO** — at the bell everyone freezes into a team-photo pose; the
  photo freezes at the worst moment of each player's day and hangs on the wall
  the next day (render it with ViewportFrames or the avatar headshot API, framed).

## "Natural", not announcements (the owner was explicit)

At least HALF of every lane's events must have NO top banner. They happen in the
world: a body, a prop, a sound, a camera move, a TV, a terminal popup. The
existing banner style ("HEADLINE IN CAPS" / "Dry one-line sub.") is for the ones
whose joke IS the announcement (GG FRICKING EZ, the MONEY BELT, THE BURN).

## Owner's taste (hard rules)

Navy + gold + WHITE text; grey only for labels, never values; nothing under 14 px
at 1393x841; UI sized/positioned in SCALE, not offset; reuse real screens, never
look-alikes; deadpan copy; no exclamation marks; PG-13. No zoom-scaling pixel
BillboardGuis for world labels. Women NPCs on the slim body. Hero props in
Blender — Parts are acceptable now but list each as a Blender TODO in docs/notes/ISSUES.md.
Names: key on Player.Name, render DisplayName via `Names.upperForUser`. Everything
(costumes, ragdolls, scaled limbs, colour, moved props, camera) restored at the
bell, on respawn/leave, and at run end. Bull = luck for two-sided events. Dev
panel: NO new tabs (the rail is full) — add actions to existing groups.

## How to work

- Read first: `docs/notes/HANDOFF_WHATS_LEFT.md` §1, `docs/notes/HANDOFF_CONTINUE.md` §2–§3,
  the top 3 entries of `docs/notes/ISSUES.md`, and the code you are extending
  (`Services/Pranks.luau`, `SetPieces.luau` + `SetPiecesMemes.luau`,
  `Stunts.luau` + `StuntsMemes.luau`, `NpcFactory.luau`, `Fortune.luau`,
  `Events.luau`, `Main.server.luau`, `DevPanel.luau`, and an existing test suite).
- Syntax-check every file you touch:
  `~/.rokit/tool-storage/lune-org/lune/0.10.5/lune.exe run tools/syntaxcheck.luau <files>`
- Luau traps: a statement starting with `(` after a line ending in `)`;
  `x and nil or y` is always y; field+method same name collide; TextWrapped before
  TextScaled; `shared/ActorCollision.actor(model)` on rigs; WeldConstraints record
  offset late (Weld with C0); catalog R15 rigs use AnimationConstraint +
  BallSocket joints, not Motor6D; GetPartBoundsInBox ignores CanQuery-false parts;
  imported MeshParts carry a baked -90° X rotation (Size.Y is depth).
- Measure, never look: `screen_capture` does not work. Read positions, sizes,
  TextBounds from the datamodel. Camera shots bound to RenderStepped cannot be
  measured through the MCP — say so rather than guess.
- Every Studio run is dev-tainted (no real Cash). Leave it.

## Studio (one window, shared — follow exactly)

- Place: **Broke Street (placeId 75778569375588)**. Find its studio_id with
  `list_roblox_studios` (ids change when Studio restarts). Never touch any other
  studio (e.g. Animal Boxing).
- **Lock:** before resync or Play, take the lock atomically:
  `mkdir "C:/Users/you/AppData/Local/Temp/claude/C--Users-you-OneDrive-Desktop-brokeStreet/246e2e82-9773-47ac-b003-5f5f9b5fbb67/scratchpad/studio.lock"`
  — if it fails, someone else has Studio: do code work and retry later (check
  every few minutes; use the Monitor tool or a background `until mkdir …; do sleep 30; done`).
  Write your lane letter into `studio.lock/owner`. Hold it at most ~20 minutes,
  ALWAYS stop Play before releasing, then `rm -rf` the lock dir. A lock older
  than 40 minutes (check `owner`'s mtime) is stale and may be removed.
- Resync: the sync server must answer `curl -s http://127.0.0.1:8777/manifest`;
  if it does not, start it: `python tools/syncserve.py` (background). Then paste
  `tools/resync.luau`'s contents into `execute_luau` in **Edit**.
  The resync pushes EVERYONE's current code — that is why every module must
  install behind a guarded pcall.
- Tests: Play, then in the Server datamodel
  `game.ServerStorage.BS_Debug:Invoke("tests","start","<YourSuite>")`, poll
  `:Invoke("tests","summary")` in short calls (MCP times out ~60 s),
  `:Invoke("tests","report")` for detail. Run only your suites.
  If Studio refuses `require`/the hook ("additional values for the Capabilities
  property"), report it honestly — never claim an unrun test passed.

## Finish line per lane

All your events built, your suite green in Studio (or honestly marked not run),
a dated entry at the TOP of docs/notes/ISSUES.md (below "## Open") headed
`## 2026-10-03 — lane <X>: <events>`, and a short final report:
what was built, test numbers, what is unverified, Blender TODOs.
