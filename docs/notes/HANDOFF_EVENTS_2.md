# HANDOFF — THE EVENTS LANE, PART 2: WIRING

**Paste this whole file into a fresh chat.** Read
`docs/notes/HANDOFF_CONTINUE.md` first for the project as a whole; this file is only
the events lane, and it assumes you have read that one.

`docs/notes/HANDOFF_EVENTS.md` is still the design brief for this lane — the slate,
the pipelines, the tiers. **Its §7 is wrong** (it routes props through Cube 3D,
which fails server-side here); §7b, appended later, corrects it. §8b and §8c are
the two idea slates.

---

## 0. Where this stands in one paragraph

The props are **built and imported**. The events are **in Config, classified
and rolling**. The mechanics are **wired and measured**. What is missing is the
**acting**: eight cosmetic scenes are written but have never once run, and the
client effects file has never reached the place. Nothing is broken — the last
session ended with code on disk that Rojo had not synced. Start by getting that
sync to land, then verify the eight scenes, then build the four things in §5.

---

## 1. FIRST, THE TRAP THAT WILL COST YOU A CYCLE

**The Rojo Studio plugin disconnects every time a playtest starts.** Measured
three times. `rojo serve` keeps answering the whole session; the *plugin* drops
on Play and does not come back on Stop. Everything you edit after that sits on
disk and never reaches the place.

It fails **silently and misleadingly**: the playtest runs the OLD module and
behaves plausibly, so it reads as *"my change did not work"* rather than *"my
change is not there."* That is exactly how a session was lost chasing a bug in
code that was never running — 8 interns spawned, 0 moving, 0 props tipped, all
of it the previous version.

**Working order:** connect → edit → *confirm the sync landed* → playtest →
**reconnect** → next edit.

**The confirmation, before trusting any playtest result:**

```lua
-- Edit mode
for _, d in ipairs(game:GetService("ServerScriptService"):GetDescendants()) do
    if d.Name == "SetPieces" then print(#d.Source) end
end
```

```bash
wc -c src/server/Services/SetPieces.luau
```

If those two numbers differ, reconnect before doing anything else.

**At the time of writing:** `rojo serve` is **not running** and Studio is
closed. Start with `rojo serve` (port 34890, from `default.project.json` — no
flag needed), open the place, Plugins → Rojo → Connect.

**Last known place state: STALE.** The place had `SetPieces` at 29,884 bytes;
disk is 43,206. `src/client/SetPieceFX.client.luau` has never synced at all.

---

## 2. What is verified, and what the numbers were

Everything here was measured live in a playtest. Do not re-derive it.

**Startup, clean, no warnings:**
```
[Fortune] 16 fortune + 7 market + 10 colour events, all classified
```

**The short people** — 8 released against 18 permitted targets:
```
day one    18 of 18 disturbed
           TRC_Bin        moved 0.62  up=0.08    tipped on its side
           FAN_DeskFan    moved 3.95  up=-0.12   swept onto the floor
           MSE_Mouse      moved 4.06  up=0.12
the bell   0 still wrong, 0 interns left
day two    10 disturbed again   <- targets re-arm, not a one-shot
```

**The colour budget** — a colour event fired and Fortune's own `sinceLast` was
untouched, which is the entire reason the second pot exists.

**`wire`** — no SEC scene running, so she got through: **+$6,300** and **Heat
12**, which is `OFFSHORE_MOVE` exactly as configured.

**`drain`** — **$1,000 charged over 3 seconds**, then `stopDrain()` and **$0
over the next 3**.

**Batch 7 import** — 7 props, 27 parts, **coloured 558, MISSED 0**, nothing
unclaimed.

**Texture ids** — all six load at runtime (`AssetFetchStatus.Success`). The old
personal-account ids still fail, which is the proof it was ownership.

**Dressing pass** — 31 cash faces, 8 certificates, 0 stale textures.

---

## 3. What is written but HAS NEVER RUN

> **STALE (noted 2026-10-04, L2).** Everything in this table has since run and
> been verified (docs/notes/ISSUES.md 2026-09-29 onward; the Scenes, Pranks, PenCoffee and
> Bathroom suites). Do not re-verify from this list. The one current list of
> what is open is `docs/notes/OPEN_ITEMS.md`.

All of this is on disk and none of it has executed once. **Verify it before
building anything new.**

| Where | What |
|---|---|
| `SetPieces:poolParty` | six props right of centre + sunglasses on the bull, 30s |
| `SetPieces:bullDressed` | the sunglasses alone, until the bell |
| `SetPieces:chimp(back)` | glides the room at z=16; `back` wears `TIE_Tie` |
| `SetPieces:goldfish` | bowl on a random desk, an intern comes, `FSH_Fish` destroyed |
| `SetPieces:chairThief` | an intern sits in a real `CHR_VehicleSeat` |
| `SetPieces:wetFloor` | mop + A-frame placed, clients drop character friction |
| `SetPieces:lightsOut` | a `ColorCorrectionEffect` ramp |
| `SetPieces:trousers` | one random player loses their Pants |
| `src/client/SetPieceFX.client.luau` | the client half of wetFloor and lightsOut |

**How to verify them.** Sync, then in a playtest:

```lua
local hook = game:GetService("ServerStorage").BS_Debug
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
hook:Invoke("round", "startRun", { "Tester" }, "Broker")
hook:Invoke("round", "_beginTrading")
hook:Invoke("setPieces", "onPhase", Config.PHASE.TRADING)

-- any colour event by id; the telegraph is 2.5s, so it lands shortly after
hook:Invoke("fortune", "triggerColour", "POOL_PARTY")
```

Ids: `INTERN_SWARM CHAIR_THIEF CHIMP CHIMP_BACK POOL_PARTY GOLDFISH
BULL_DRESSED WET_FLOOR TROUSERS LIGHTS_OUT`.

**What to measure, not look at** (`screen_capture` times out on this setup —
`RenderStepped` never fires when Studio is driven through the MCD):

- props landed: count models under `Workspace.BrokeStreet_Stage`
- nothing intersects: box-cast each placed prop and check it hits only floor
- the bell tears down: `onPhase(Config.PHASE.SHOP)` then assert that folder is
  empty **and** that a second day still works
- the chimp actually moves: sample its pivot twice a second and check the
  distance travelled is close to 52 studs
- `trousers`: read the chosen character's leg part `Color` and assert the
  `Pants` instance is gone, then assert both come back on the bell

**Two things I expect to be wrong on first run**, so check them first:

1. **The wet floor may not read as sliding.** Roblox's Humanoid controller is
   deliberately sticky and fights low friction. If it is too subtle, the dial is
   `SLIP` / `SLIP_WEIGHT` in `SetPieceFX.client.luau`. Do **not** reach for
   `PlatformStand` — that takes the player's control away, which every event in
   this slate is forbidden from doing.
2. **The bull's sunglasses offset.** They are placed off `BUL_Face` (the
   MeshPart carrying the eyes) with a hand-picked `CFrame.new(0, 0.06, -0.30)`.
   The *anchor* is right and will survive the statue moving; the 0.30 is a
   guess. Measure `BUL_Face.CFrame` against the glasses' bounding box and
   correct it once.

---

## 4. Decisions already made — do not re-litigate these

Each of these cost a conversation. They are settled.

- **Blender only.** Cube 3D (`generate_mesh`) fails server-side in this
  project. `assets/ASSETS.md` is authoritative; `docs/notes/HANDOFF_EVENTS.md` §7 is not.
- **Cosmetics have their own roll.** `Config.COLOUR` / `Config.COLOUR_EVENTS`,
  driven by `Fortune:_tickColour`. They were in the blessing pool, where each
  one could fire *instead of* a real blessing — one row was 17% dilution, the
  full slate would have been 60%. `INTERN_SWARM` was moved out and the old row
  is stripped by id.
- **The chimp glides, it does not walk.** It is on rollerblades. It is one
  rigid model moved as a rigid body; a Humanoid walk cycle fights the skates.
- **The short people never collide with players.** Eight interns shoving four
  people off their chairs is not funny twice. They act on *furniture* instead.
- **Chairs are off-limits to the interns.** `ChairService` makes them physics
  `VehicleSeat`s with an `AlignOrientation` holding them upright; tipping one
  fights that constraint.
- **The FBI boat is a patrol boat, not a yacht.** A yacht puts the player on
  the winning side of the frame at the moment the run collapsed.
- **One banknote, not four denominations.** Nothing in the game ever read a
  value off a stack.
- **Images must be uploaded through Asset Manager**, because the place is
  group-owned. Personally-uploaded images silently never render — that is why
  the currency and certificates had never appeared in-game.

### The design filter Andrew gave, which is the compass

She liked **Sell Me This Pen** and **The Chimp**. She called **the marching
band** and **the goldfish** corny.

> **An event is funny if it happens TO the players and they have to react to
> each other, or if it is so stupid it needs no setup. It is corny if it is
> theatre you stand and watch politely.**

The corollary: the funniest events are usually the **cheapest**. A vignette
needs rigs, instruments and a soundtrack. "One of you has lost their trousers"
needs nothing.

**The marching band props are built and there is no scene for them, on
purpose.** She named it as the corny one. Do not build that scene without
asking her.

---

## 5. What to build next, in order

> **STALE (noted 2026-10-04, L2).** 5.1-5.4 are done: §3 is verified,
> PEN_PITCH / COFFEE_RUN pay out (PenCoffee suite), the courier rig exists,
> and BATHROOM's second beat (the accusation, now queued behind any banner)
> and the newspaper shutting are built (Bathroom suite). For what is still
> open, read `docs/notes/OPEN_ITEMS.md`, not this section.

### 5.1 Verify §3. Nothing else until that is done.

### 5.2 `PEN_PITCH` and `COFFEE_RUN` — the two that pay out
Both rows are already in `Config.FORTUNE_EVENTS` as `kind = "cosmetic"`,
because the payout depends on *who pressed the button* and that is
`Interactables`' business, not Fortune's.

Read the header of `src/server/Services/Interactables.luau` first — it explains
the find-or-build prop resolver and the prompt system in full, and it already
owns `DESK_FLIP`, `BULL_RUB`, `VENDING` and others.

- **The pen**: `PEN_Pen` on every desk, prompt `SELL ME THIS PEN`. First player
  to use it gets a bank credit; everyone else gets a banner saying they were too
  slow. `Config.EVENT_TIERS.PEN_PITCH = 0`, duration 20s.
- **The coffee run**: `TRY_CoffeeTray` by the lift, prompt `SOMEBODY HAS TO GO`.
  Whoever takes it cannot trade for `Config.COFFEE.AWAY` (15s) and gets
  **nothing**; everyone else gets `Config.COFFEE.BONUS` (0.05 of quota). Nobody
  goes within 30s and the floor takes `Config.COFFEE.SPITE`
  (`COFFEE_SPITE`, 5 Heat). The tuning table is already there.

### 5.3 THE WIRE's courier — the last rig
The **mechanics are already built and measured** (`kind = "wire"`,
`Fortune:setCaughtHook`, wired in `Main` to `sp.scene == "SEC"`). What is
missing is the person.

`ServerStorage.SetPieces` has `SEC_Agent`, `SET_Officer`, `INT_Intern`,
`BROADCAST_Set`. Build `WIR_Courier` the same way — **in the `Edit` datamodel**,
or it is discarded when the playtest stops. Clone `SEC_Agent`, recolour to a
coat that does not fit, and weld `WIR_CashTape` to the torso; that prop's origin
is the torso centre precisely so the weld is
`panel:PivotTo(torso.CFrame * CFrame.new(0, 0.2, 0))`.

Then a scene: she walks the length of the floor to the lift and leaves. **This
is the best event in the slate** — it is the only one whose outcome depends on
another event already being on the floor, and nothing in the game currently
does that.

Rig-building gotchas are in `docs/notes/HANDOFF_EVENTS.md` §7 (that part is still correct):
`HumanoidDescription.HeightScale` does nothing in Edit, use `Model:ScaleTo`;
weld accessories with an explicit `Weld` and a `C0` computed at build time; kill
the `Animate` LocalScript.

### 5.4 `BATHROOM`'s second beat
The row exists and charges a plumber's bill. The funny half is not built: after
`accuse` seconds (14, on the row), a second banner names a random player.

> IT WAS [PLAYERNAME].

No evidence. No appeal. Use `Names.upperForUser` — the project keys on
`Player.Name` and renders `DisplayName`; see the Names convention.

**The better version needs News to grow a feature.** Shutting the bathroom
should take the **toilet newspaper** off the floor — one of three surfaces News
posts to — for the rest of the day. That is a real mechanical cost attached to a
third-grade joke, and it is the version worth building. `News.luau` currently
has no way to disable a surface.

### 5.5 Still unbuilt beyond that
- **Audio.** Nothing has any. The chant, the band, the helicopter. **Verify
  every id loads** (`PreloadAsync`, check `IsLoaded` and `TimeLength`) — a dead
  id is silent, and silence reads as "not implemented" rather than as a bug.
  The same rule caught the images; it has never been applied to audio.
- **The FBI boat ending.** `BOT_FBIBoat` is modelled and imported and wired to
  nothing. It replaces the collapse card when a run ends in `COLLAPSE` with high
  Heat. `Round:_collapse()` already fires `RunSummary` and `Alerts` renders the
  card; there is a `CASHOUT` ending of the same shape with one `survived` flag
  between them. **Add a third rendering, not a third code path.**
- **THE LEAVING DO**, the matching `CASHOUT` ending. See §8b.12.
- The rest of §8b and §8c.

---

## 6. Where things are

| | |
|---|---|
| Design brief, slate, tiers | `docs/notes/HANDOFF_EVENTS.md` (§7 wrong, §7b corrects) |
| Idea slates | same file, §8b (12) and §8c (10 + the filter) |
| What happened and why | `docs/notes/ISSUES.md`, entries dated 2026-09-27/28 |
| Asset manifest + pipeline | `assets/ASSETS.md`, Batch 6 and Batch 7 |
| Event rows and tuning | `src/shared/Config.luau`, **appended at the end** |
| The rolls | `src/server/Services/Fortune.luau` |
| The scenes | `src/server/Services/SetPieces.luau` |
| Client effects | `src/client/SetPieceFX.client.luau` |
| Prop import | `assets/import_props.luau` (paste into the command bar) |
| Colour regeneration | `python assets/propcolors.py` |
| 2D art | `python assets/textures/make_textures.py` |

**Config is append-only.** Other lanes own that file. Add at the end, or use
`table.insert` / direct key assignment. There is a precedent block — search for
`THE COLOUR BUDGET`.

---

## 7. The two rules that are never bent

1. **NO ELEVATOR DING.** It is the sound of someone getting arrested and must
   never play for any other reason. Doors are borrowed silently via
   `arrest:borrowDoors(open)`, which refuses while an arrest is running. An
   arrest always wins.
2. **Everything is torn down on the closing bell.** `onPhase` calls
   `_clearStage`, which now also calls `_undress`, `_chaosRestore` and the
   trouser restore, and bumps `dressToken` / `chimpToken` so a scene still
   counting down cannot reach into the next day.

And the one that fails loudly if you forget it: **add an event row without a
`Config.EVENT_TIERS` entry and it is treated as MAJOR.** Watch the console for
`[Fortune] N fortune + M market + K colour events, all classified`.
