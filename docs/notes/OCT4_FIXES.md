# The owner's second playtest (2026-10-04)

Shared rules, taste, the Studio lock and the resync workflow are exactly as
in `docs/notes/OCT3_BUILD_PLAN.md` — read it and follow it. Rojo is serving on
34890 (the plugin drops on Play); the resync tool is still the way to push
code before a playtest (`python tools/syncserve.py` if 8777 does not answer).
Never publish. Three workers run in parallel; re-read shared files before
every edit. Her screenshot of FACEPLATE:
`C:/Users/you/AppData/Local/Temp/claude/C--Users-you-OneDrive-Desktop-brokeStreet/246e2e82-9773-47ac-b003-5f5f9b5fbb67/images/9.png`

## P1 — GRR MONDAYS look (OfficeComedy, UI/Faceplate, UI/Throwback, OfficeComedy.client)
1. **White, not cyan — WHITE-OUT (correction fluid).** Her call (she chose it
   over a dry powder). The printer jams and sprays correction fluid: white
   splats on the player (clothes, body, accessories → white/off-white, matte),
   a small "WHITE-OUT" bottle prop rolling away, white flecks, not drips
   running down the face. Keep it PG: splats and a coating, nothing that
   lingers on the face as goo. Restore paths unchanged; tests assert white.
2. **FACEPLATE post looks messed up** (screenshot 9.png): huge cyan blobs sit
   over the photo, the title "GRR MONDAYS" collides with things, the comment
   reads "whoisthis" (spaces lost — find why: probably a text filter, a font
   or a gsub). Make the post clean: a clean framed headshot of the player with a
   light, subtle white-out splat overlay (a few small splats at the edges, not
   covering the face), tidy header row (bear avatar, "the bear", "Just now"),
   the caption "GRR MONDAYS" on its own line, likes/comments row, 2–3 comments
   with normal spacing. Reuse the phone's own components and Theme.
3. **The TV card** for it also "looks weird": same treatment — clean photo,
   subtle splats, readable caption. Measure every label in the Client
   datamodel at 1393x841 (nothing under 14 px, no overlap, Scale not offset).

## P2 — event pacing: "events at the best times, not the worst"
She got THREE events at once on day 1. Her rules:
- Never a pile-up: one event at a time, with breathing room between them.
- **Day 1 is laid back**: few events, mostly mild ones. Intensity ramps over
  the run (later days busier and wilder).
- Events land at GOOD moments, not bad ones: not while the player is in a
  margin call / boss fight / liquidation beat, not in the first seconds of
  the day or the final seconds before the bell, not while a camera beat
  (elevator, photo, assemble, bullet time) or another scene is running.

Build ONE director (`src/server/Services/EventDirector.luau`) that every
random scheduler asks before firing: Fortune (fortune + colour rows), Events
(market), Pranks, SetPieces random scenes, SetPiecesMemes, OfficeComedy,
OfficeDrills, Spectacle, Bodies (the sneeze, the crawl roll), Mechanics
(GG offers? — the SAY IT offer is player-triggered, leave it; the chant / Vera
schedule), News bulletins are NOT events (leave them). API e.g.
`director:request(kind, weight, opts) -> boolean` (grant/deny + reserve a slot
for its duration) and `director:done(kind)`. Config block: per-day budget
(e.g. day 1: 2–3 events, all tier ≤ 1; then rising), global gap (e.g. ≥ 25 s
between any two starts), quiet windows (first 20 s, last 15 s), and the
"bad moment" checks above. Dev-panel buttons and tests must BYPASS the
director (explicit `force`), so nothing in the suite or the NEW tab breaks.
Find every scheduler by grepping for its random rolls / `task.delay` timers;
list them in the ISSUES entry. Test: simulate 7 days and assert no two
starts within the gap, day-1 count within budget, none inside quiet windows
or during a margin call; plus the existing suites still pass.

## P3 — bodies, the chimp, Vera, banana peels
1. **ASSEMBLE SHOT and GROUP PHOTO duplicate the player**: her real
   character stays where it was and a stand-in copy appears in the shot. Use
   the REAL characters: move each player into position (escort-anchor as the
   arrest/elevator do), pose them, then put them back exactly — no clones of
   players. (NPC stand-ins only for players who can't be moved, e.g. jailed;
   say so.) Also make sure no stand-ins are left over afterwards.
2. **The chimp**: she likes the suit now, but "the one going on his back is
   weird — maybe he has a disease": something on the chimp's BACK looks wrong
   (likely the cloned, dyed torso/arm mesh shells at 1.05x showing patches on
   the back, or the shirt V / tie poking through). Inspect every part on the
   chimp's back side and fix it so the jacket back reads clean.
3. **VERA needs a name**: the ball "just looks like he's walking around".
   Make it obvious it's VERA: a world-scaled name tag (SurfaceGui on a small
   sign she carries, or a nameplate on her, NOT a pixel BillboardGui), and she
   says "It's me. It's VERA." in a chat bubble when she arrives. Add a sound
   slot `MECHANICS.VERA.SONG_ID = 0` she plays on arrival if set (the owner may
   make her own song).
4. **Banana peels make you slip**: the chimp's dropped peels — a player who
   steps on one slips: feet out, a short ragdoll via
   `require(Services.Bodies):ragdoll(player, ~1.6)` with a forward slide, the
   peel flies off and is removed. Once per peel. Tests: a player walked over a
   peel ragdolls and recovers exactly.

## Finish line per worker
Done and measured in Studio, the touched suites run, a dated docs/notes/ISSUES.md entry
at the top (below "## Open") headed `## 2026-10-04 — P<n>: <items>`, and a
short final report.
