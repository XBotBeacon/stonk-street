# The owner's playtest, 2026-10-06

Shared rules, taste and workflow: docs/notes/OCT3_BUILD_PLAN.md (Config is split —
new blocks at the END of src/shared/ConfigLate.luau's function body). **The
owner is playtesting in Studio: do NOT use Studio until the lead says it is
free.** Code + `~/.rokit/tool-storage/lune-org/lune/0.10.5/lune.exe run
tools/syntaxcheck.luau <files>` + lune logic checks only; write the Studio
tests now; list what must be measured later. Never publish. Re-read every
shared file right before editing; label edits `-- OCT6 <lane>`.

Her screenshots (Read them):
`C:/Users/you/AppData/Local/Temp/claude/C--Users-you-OneDrive-Desktop-brokeStreet/246e2e82-9773-47ac-b003-5f5f9b5fbb67/images/`
10.png GLOW UP shades (round gold rims) + lasers · 11.png THE PUMP's "$BEACON
NOT A REAL TICKER" board · 12.png THINGS TO SAY flipchart (bottom half grey) ·
13.png THE MONEY BELT intern (the cash wrapped round his FACE, not his chest) ·
14.png the cash counter's "COUNTED TODAY $19,491" floating plate · 15.png the
default Roblox ProximityPrompt "E FLIP THE DESK".

## F1 — randomness and the liquidation beat
- "I keep getting the same events. VERITY always pops up at the start of the
  round. GRR MONDAYS always pops up. Nothing here is really random." Causes to
  check: GRR MONDAYS reserves a day-1 slot EVERY run (by design — make it a
  chance per run, ~30%, and never two runs in a row for the same server/player
  if trackable); VERITY's greeting ("Hi. The firm has installed me.") fires at
  the start of every run (make her arrival a chance per run, not every run, and
  never in the first minute); look for any other "every run / every day"
  guaranteed beats (morning debrief chain/big head, the phone's first call at a
  fixed time, the first colour event) and make them chance-based. Also confirm
  the 2026-10-05 pacing work (shuffle bag, budgets, seeding) is actually what
  runs — the owner may have been on stale code; re-check the code paths anyway.
  Add a test: over 20 simulated runs, no single event appears in > 60% of runs'
  first 90 s, and the run-start beats vary.
- Liquidation: "LIQUIDATE ME and BULLET TIME look good. But we need a more
  concise system on when they pop up and when you actually get dragged to the
  elevator." Design + build clear rules (Config numbers), e.g.: bullet time only
  on a BIG liquidation (≥ a share of the player's stake/bank, or ≥ x25), the
  drag to the lift only for the WORST one of the day per player (or ≥ a larger
  threshold), small liquidations = a short ragdoll on the spot + stand back up;
  never twice in 60 s for the same player; never during another camera beat.
  Write the rules at the top of Bodies.luau and in the ISSUES entry.

## F2 — camera and staging
- GROUP PHOTO: "a navy circle whooshes in and out before the flash" — find the
  transition (CameraBeat/iris/vignette/terminal-glass panel) and replace it with
  a clean white camera flash (or remove it).
- ASSEMBLE SHOT: "puts the camera inside the bull, I can't see anything." The
  orbit/framing must treat the bull (and every prop) as an obstacle — pick the
  open side, raise the camera, or stage the ring away from the bull.
- THE ELEVATOR: the boss takes far too long to reach the player and to walk
  them to the lift. Shorten it hard: the boss appears near the player (or the
  lift doors), the walk is short/fast, the ride stays as is. Target ≤ 4 s
  before the doors close.
- THE BURN: keep the player INSIDE the building. The fire burns OUTSIDE the
  window (the balcony/pile outside), the player watches through the glass, and
  the firefighter on the ladder looks IN at the player. Keep the fire dept.
- THE MONEY PILE: the forklift dumps "a green translucent box" instead of
  money — the pallet/load is a translucent placeholder; it must visibly be cash
  bricks (the CSK/banknote meshes) that tumble out.
- SPOOKY SEASON "appears not to be working" — find out why (fired from the
  PLAYTEST row? EventDirector gating? pumpkins not placed because desks are
  full? the ghost?) and fix.

## F3a — stunt looks
- GLOW UP shades (10.png) "too circular — make them more mog": angular
  wayfarer/aviator, dark lenses, thicker frame; still fitted by HeadFit. The
  fan intern stands too close — move her farther back.
- THE SNAP: the suits get "extrapolated over my face" — the outfit swap is
  drawing clothing over the face/head; fix so the head/face stay. (Turning fully
  gold at the end: she likes it — keep.)
- THE PUMP: on a bulky avatar the arm growth is not visible — make it read
  (larger scale on already-wide arms, a visible pulse/vein glow, bigger push-up
  motion). The board (11.png) confuses her: make it say what it is ("YOUR
  STOCK · $BEACON" / "PUMP AND DUMP"), clearly tied to the player.
- THE MONEY BELT (13.png): the cash is wrapped round the intern's FACE — it must
  sit on chest/torso/limbs. She expected a woman intern: use a slim woman
  NpcFactory rig for the money belt carrier.

## F3b — world looks
- THINGS TO SAY flipchart (12.png): the bottom half is grey, top white — make
  the whole page read as paper (the mesh/face colours or the SurfaceGui size).
- The cash counter's "COUNTED TODAY $19,491" plate (14.png): make it look good —
  a proper display on the machine (SurfaceGui on the counter's screen, navy +
  gold, readable), not a floating dark plate.
- The quota board on the wall opposite the TV ("DAY 1 QUOTA SELL OFF …") looks
  bad — redesign it (navy+gold+white, clear hierarchy, readable at 30 studs).
- The raccoon "looks stupid, like a little circle guy" — a proper Blender model
  (stout, round, short legs, ringed tail, mask, believable), batch pipeline as
  before (docs/HANDOFF_WHATS_LEFT §1; PropMesh; uploads via tools/roblox_assets.py,
  key in .env never printed). The import needs Studio — prepare everything and
  leave the import for when Studio is free.

## F4 — a custom 3-slot hotbar
Replace the Roblox backpack/hotbar (it "does not work the best"): a custom
3-slot hotbar (keys 1–3, tap on touch, gamepad bumpers/D-pad per S4's
InputHints), navy+gold, Scale, showing each tool's name/icon and a stack count
(multiples of one item stack in one slot). Max 3 distinct items: trying to take
a 4th shows a deadpan "HOTBAR FULL" toast and refuses. Disable the CoreGui
Backpack. Every place that gives a tool (Interactables, Stations, Purchases,
Passes, Gold Flex lend, the shop) must go through one server-side inventory
API that enforces the cap and stacks. Equip/unequip must still work with the
existing tools (money gun, cigar, champagne, cheque, brick phone, snacks…).

## F5 — make the shop make sense
She could not tell what the passes do or where they go: "Where do I equip the
wardrobe stuff? What happens with Gold Flex? Extra loadout slots — I think it's
infinite. What is the Floor Boss? What is the corner desk for?" For every pass
and Cash item: (a) the shop card says in one line WHAT you get and WHERE/HOW you
use it ("Wear it: Shop → Wardrobe → EQUIP", "Sit at the gold corner desk by the
window", "Your money gun turns gold"); (b) after buying/granting, a short
"HOW TO USE" card points at the right place; (c) the Wardrobe/equip screen is
easy to find from the shop (a button); (d) loadouts: explain/limit clearly
(3 saved outfits) and show the slots so it's obviously not infinite; (e) the
corner desk has a small plaque in the world ("RESERVED · FLOOR BOSS"). Reuse
menu components; deadpan copy.

## Finish line per lane
Code done + syntax-checked, Studio tests written, a list of what to measure,
an docs/notes/ISSUES.md top entry `## 2026-10-06 — <lane>: …` that says Studio NOT run,
and a short final report.
