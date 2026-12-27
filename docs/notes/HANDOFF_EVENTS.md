# HANDOFF — THE EVENTS LANE

> ## ⚠️ READ `docs/notes/HANDOFF_EVENTS_2.md` FIRST
>
> This file is still the **design brief** for the lane — the slate, the
> pipelines, the tiers, and the two idea slates in §8b and §8c. It is no longer
> the state of the work.
>
> The props are built and imported and the events are wired. **§7 of this file
> is wrong** — it routes props through Cube 3D, which fails server-side here;
> §7b corrects it. Where this file and `docs/notes/HANDOFF_EVENTS_2.md` disagree about what
> exists, the newer one is right.

**Paste this whole file into the new chat.** It is written to be enough on its
own; you should not need to read the rest of the repo to start.

---

## 0. What this lane is, in one paragraph

STONK STREET is a Roblox co-op Wolf-of-Wall-Street trading game. Four players
share one bank account and trade leveraged assets in five-minute days. The
trading simulation is finished and calibrated. **The comedy is not.** The owner's
words, 2026-09-27:

> "This is Wolf of Wall Street after all. It isn't just like a funny Roblox game,
> it IS the funny Roblox game... We need better events. That is it, that is the
> TLDR... the comedic aspect is the whole point people want to click on the game
> anyway. Because no one — I mean yeah, people want to trade. But that option's
> already out there in Roblox. We need the fun stuff. And there's none of that.
> There's none of it. This is supposed to be a fun friends game."

Your job is the fun stuff. Not banners — **set pieces**. Things that walk into
the room.

---

## 1. Project, and the rules you cannot break

- Root: `C:\Users\you\OneDrive\Desktop\brokeStreet`
- Studio place: **"Broke Street"**, placeId `75778569375588`
- Owner: Andrew. **PG-13 throughout, no exceptions.**

**Workflow:**
- **Code** lives in `src/` and reaches Studio through **Rojo live-sync**. Never
  hand-edit scripts in Studio; Rojo overwrites them.
- **Geometry and instances** go in through the **Studio MCP**
  (`mcp__Roblox_Studio__*`).
- **Anything that must persist must be created in the `Edit` datamodel.**
  Creating a rig with `datamodel_type: "Server"` during a playtest puts it in the
  runtime datamodel and it is discarded the moment play stops. This has already
  cost one full build-and-test cycle in this project.
- **Verify by measuring, not by looking.** `screen_capture` times out on this
  setup essentially always — `RenderStepped` never fires when Studio is driven
  through the MCP, so there is no frame to capture. Read sizes, positions,
  raycasts and `TextBounds.Y` back out of the datamodel instead.
- **Do not edit `src/shared/Config.luau` in place.** Append at the end, or use
  `table.insert` / direct key assignment on the existing tables. Other lanes are
  in that file. There is already a precedent block to copy — search for
  `THE INTERNS`.
- Studio is shared with other chats. Say so before a long Studio stretch.
- Log what you did in `docs/notes/ISSUES.md` under a new dated heading when you finish.

**Owner's taste, non-negotiable:**
- Navy + gold + **WHITE** text. Grey body text reads to her as generic AI work.
  Grey the *label*, never the *value*.
- **Nothing under 14px** on screen at a 1393x841 window. Measure `TextBounds.Y`
  live; do not trust `TextSize`. Three separate 7-13px bugs have already been
  found and fixed in this project by measuring.
- Deadpan copy. The situation is the joke. Never "Wanna flip a desk, champ?"

---

## 2. How events actually work here

**Three separate pipelines can put something on screen.** Knowing which one you
want is the first decision for every event you build.

### 2a. `Fortune` — things that happen TO THE FIRM
`src/server/Services/Fortune.luau`, table `Config.FORTUNE_EVENTS`.

Rolls roughly `Config.FORTUNE.PER_DAY = 1.2` events per day. Each has a
**telegraph → land → end** shape with `Config.FORTUNE.TELEGRAPH = 4` seconds of
warning. A row looks like:

```lua
{ id = "YACHT_BILL", good = false, kind = "bank", amount = -0.06,
  label = "THE YACHT BILL",
  telegraph = "AN INVOICE JUST HIT THE FAX",
  headline  = "SATURDAY'S YACHT PARTY INVOICE ARRIVED",
  blurb     = "The ice sculpture alone was more than an intern's salary." },
```

`kind` is dispatched in `Fortune:_land`. The ones that exist:

| kind | effect | `amount` means |
|---|---|---|
| `bank` | credit/debit the shared Bank | fraction of TODAY'S QUOTA, signed |
| `fees` | override the trading fee multiplier | the new multiplier (0 = free) |
| `leverage` | cap max leverage | the cap |
| `winBonus` | % bonus on a winning close | the fraction |
| `parachute` | refund the next liquidation | — |
| `heat` | add Heat | a key from `Config.HEAT_SOURCES` |
| `heatDown` | remove Heat | a number |
| `lock` | freeze all trading | Heat key; `duration` is the freeze |
| `fatFinger` | half-close the biggest open position | fraction closed |

**An unrecognised `kind` falls straight through and does nothing mechanical.**
That is the supported way to make a purely cosmetic event — use
`kind = "cosmetic"`. `INTERN_SWARM` is the worked example.

`duration` on a row makes it a timed effect that fires an `end` beat when it runs
out.

### 2b. `Events` — things that happen TO THE MARKET
`src/server/Services/Events.luau`, table `Config.EVENTS`.

Weighted pick per day, at most one of each id per day (`_firedToday`). Moves
prices. A row:

```lua
{ id = "FLASH_CRASH", label = "FLASH CRASH", kind = "ramp",
  scope = "all", magnitude = -0.075, duration = 20, recover = 0.45,
  weight = 10, minDay = 1,
  telegraph = "UNUSUAL SELLING PRESSURE DETECTED",
  headline  = "FLASH CRASH — EVERYTHING IS FALLING",
  blurb     = "Everything dumps, then claws back about half.",
  tint = "down" },
```

| `kind` | what it does |
|---|---|
| `shock` | instant one-off move |
| `ramp` | move applied over `duration`, then `recover` of it comes back |
| `drift` | bends the market's trend; `driftFlip`, `driftBoost` |
| `lock` | trading frozen, no price move |
| `hold` | (handled in the "end" path) |

| `scope` | targets |
|---|---|
| `"all"` | every asset |
| `"one"` | one at random |
| `"held"` | an asset the party is ACTUALLY HOLDING (falls back to `one`) |
| `"BTC"` etc. | that specific asset |

### 2c. `News` — things that are SAID
`src/server/Services/News.luau`, pools in `src/shared/Headlines.luau`, sources in
`Config.NEWS_SOURCES` (`TRAMP`, `MEMES`, `LCT`).

Posts land on the phone feed, the wall TV lower third and the toilet newspaper.
A **signal** post moves fair value after `Config.NEWS_LEAD_TIME` (4s); a **noise**
post moves nothing. The client is never told which is which — that is the entire
signal-versus-noise pillar (`DESIGN.md` §5) and **must not be leaked.**

The market was retuned on 2026-09-27 specifically so this works: a 3% headline is
now **7.3x** typical noise, where it used to be 1.8x and therefore invisible.

---

## 3. Severity and the day ramp — every new event needs a tier

`Config.EVENT_TIERS` maps **every** event id, from both tables, to a severity.

| tier | meaning |
|---|---|
| **0** | not harmful. Never gated. Blessings, gifts, pure comedy. |
| **1 MINOR** | costs a little or restricts you; never takes the wheel |
| **2 SERIOUS** | real money, or a restriction you cannot trade around |
| **3 MAJOR** | a large chunk of the bank, or your agency, removed |

`Config.EVENT_RAMP = { 0, 1, 2, 2, 3 }` is the worst tier allowed on each day, and
`Config.EVENT_RAMP_SHIFT` moves which day is read per difficulty (Intern −1,
Broker 0, Shark +1, Wolf +2). **Day one is clamped to tier 0 on every difficulty.**

> **If you add an event and forget to classify it, `Fortune.new` warns at startup
> and Fortune's own gate treats it as MAJOR.** Watch for
> `[Fortune] N fortune + M market events, all classified` in the console — if it
> warns instead, fix it before going further.

**Most of what you are about to build should be tier 0.** Comedy that can fire on
day one is the point.

---

## 4. Attribution — already built, do not break it

Every packet is signed at the single place it leaves its service
(`Events:_fire`, `Fortune:_announce`) with `source` and `tier`. The banner renders
`SOURCE · LABEL` with a right-aligned severity word.

- `Events` → `THE MARKET`
- `Fortune` → `THE FIRM`
- the bull → `THE BULL`

If you add a fourth voice (the desk phone is a strong candidate — a call you took
that goes wrong currently blames `THE FIRM`), give it its own source string.

---

## 5. How to build a PHYSICAL event — `SetPieces`

`src/server/Services/SetPieces.luau` is the module that makes an event walk into
the room. Read its header first; it is the pattern to copy.

**What already exists in there:**
- `SEC_Agent` — grey suit, lanyard, clipboard. Walks in from the lift, studies
  the desks for ~8s, leaves.
- `SET_Officer` x2 — navy uniform, cap, badge, **no weapon**. Stand at reception
  for the trading freeze.
- `BROADCAST_Set` — podium, backdrop, mics, a deliberately generic politician
  figure with a blank head. Shown in a ViewportFrame on the office TV.
- `INT_Intern` — knee-high (2.35 studs vs a 6.27-stud player), shirt, tie,
  oversized head. Swarms and wanders.

**The mechanics you get for free:**
- `self:_spawn(rigName, at, facing)` — clones from `ServerStorage.SetPieces`,
  puts feet on the floor, sets network ownership to the server so everyone sees
  the same walk, loads walk/idle animations.
- `self:_walk(model, to, token)` — MoveTo with a timeout that snaps rather than
  hanging a scene.
- `self:_face(model, target, time)` — eased turn on the spot.
- `self:_arrive(rigs, token, spread)` / `self:_depart(...)` — in and out through
  the lift doors.
- `self:_begin(name)` / `self:_finish(token)` — the **single-scene lock**, so two
  visitors never stack. The interns deliberately sit outside it, because chaos is
  allowed to happen during something else. Copy whichever you need.
- `self:interns(n, seconds)` — release the swarm. Capped at 8. Safe to call on top
  of anything.

**Two rules the module obeys and you must too:**
1. **NO ELEVATOR DING.** `docs/DESIGN_SYSTEM.md` §6: the ding is the sound of
   someone getting arrested and must never play for any other reason. Doors are
   borrowed silently via `arrest:borrowDoors(open)`, which refuses while an arrest
   is running. An arrest always wins.
2. **Everything is torn down on the closing bell.** `onPhase` calls
   `_clearStage()`. A scene left standing through the shop phase is a bug.

**The lift is a DOOR, not a lift.** Players cannot ride it. It is the entrance
used by arrests and by every visiting NPC. Do not block it, do not put anything
in front of it, and do not build an event whose joke depends on riding it.

---

## 6. THE EVENT SLATE

Twelve specced below. The owner wants **more, and more insane** — see §8.

Tiers are suggestions; most are 0 on purpose.

---

### 6.1 THE WIRE — tier 0, Fortune (`cosmetic`), becomes tier 2 if caught
*Naomi with the cash taped to her.*

A courier walks the length of the floor in a coat that does not fit, cash
visibly taped underneath, reaches the lift and leaves. If she makes it, the Bank
gets a wire (small, a few % of quota).

**The good part: it interacts.** If `SEC_Agent` is on the floor when she crosses,
she is caught — no wire, and it costs double, and the banner changes. Two events
colliding is the funniest thing this system can do and nothing currently does it.
Check `self.scene == "SEC"` before choosing the outcome.

**Assets:** one rig (Studio), a coat that does not close (Studio parts over the
torso), cash bundles (Cube 3D, or reuse the bill part from `Interact.client`).

---

### 6.2 DAD'S HERE — tier 0, Fortune (`cosmetic`)
A man in a cardigan walks to the middle of the floor and stands with his arms
folded. For 12 seconds:
- ticker text dims
- all SFX duck to ~20%
- the money gun **refuses to fire** (`Interactables:_phaseAllows`-style gate)
- nobody says why

Costs nothing. It is pure guilt and it will get the biggest laugh in the game.

**Assets:** one rig, cardigan (Studio parts). Needs a client hook to duck audio —
`src/client/UI/Sfx.luau`.

---

### 6.3 QUAALUDE HOUR — tier 1, Fortune (`cosmetic` + a client effect)
*Lemmon 714.*

For 20 seconds the **chart animates at half speed while real time keeps running.**
You can still trade. You cannot think fast enough. Mechanically a *delay*, not a
freeze, which is much worse and much funnier.

Implementation: a client-side render delay on the terminal and the wall boards —
draw prices from ~2s ago. **Do not slow the server.** The prices you trade at
must stay honest; only the *display* lags. That is the joke and also the only
version that is not a cheat.

**Assets:** none. Pure code. Possibly a screen-warp overlay.

---

### 6.4 THE CHIMP — tier 0, Fortune (`cosmetic`)
*There is a chimpanzee on rollerblades in the film.*

A chimp crosses the floor on rollerblades. Does not stop. Does not interact.
Leaves. Never explained, ever, in any copy.

**Assets:** chimp (**Blender** or Cube 3D — organic, worth real modelling),
rollerblades (Cube 3D). Rig it in Studio as a Humanoid so `_walk` drives it.

---

### 6.5 THE CHANT — tier 0, Fortune (`winBonus`)
*The chest-thumping hum.*

The floor starts humming. Every player character does a chest-thump animation.
For 10 seconds every winning close pays a bonus (reuse `kind = "winBonus"`, it
already exists).

The only event that **rewards being in the room together**, which is what a co-op
game should have and this one currently does not.

**Assets:** an audio loop (Creator Store), an animation (Studio or Creator Store).

---

### 6.6 SELL ME THIS PEN — tier 0, Fortune (`cosmetic`) + an interactable
A pen appears on every desk with a ProximityPrompt: **SELL ME THIS PEN**. First
player to use it gets a small Bank credit. The rest get a banner saying they were
too slow.

Copy the pattern in `src/server/Services/Interactables.luau` — the header explains
the find-or-build resolver and the prompt system in full.

**Assets:** a pen (Cube 3D, trivial).

---

### 6.7 THE MARCHING BAND — tier 2, attaches to the existing `NOISE_COPS`
The noise complaint already exists and already freezes trading for 10 seconds.
Right now nothing explains it. Give it a cause: a marching band crosses the floor
during the freeze. You cannot trade. You just watch.

Hook the same way `SetPieces:onFortune` handles `FORTUNE_NOISE_COPS`.

**Assets:** 3–4 band rigs (Studio), instruments (Cube 3D), a loop (Creator Store).

---

### 6.8 THE POOL PARTY — tier 0, Fortune (`cosmetic`)
The office briefly redecorates. An inflatable flamingo in the middle of the
floor. Sunglasses on the bull statue. The wall TV cuts to a beach. Trading
continues. Nobody acknowledges it. It all disappears after 30 seconds.

**Assets:** flamingo (Cube 3D), sunglasses (Cube 3D, scaled to `BUL_BullStatue` —
measure it, do not guess), a beach image for the TV (`generate_texture` + upload).

---

### 6.9 THE GOLDFISH — tier 0, Fortune (`cosmetic`)
*Donnie eats the goldfish.*

A bowl appears on a desk. An intern (you have the rig) walks over, stands there
for two seconds, and the bowl is empty. No banner explaining it. The blurb is
just "It was a warning to the others."

**Assets:** a bowl (Cube 3D), a fish (Cube 3D).

---

### 6.10 THE SWISS BANKER — tier 1, DeskCalls
A very calm man in an expensive coat appears at reception and offers a deal. Uses
the **desk phone card system** (`src/server/Services/DeskCalls.luau` +
`src/client/UI/CallCard.luau`) rather than a banner, so it is a *choice*.

Take it: money now, Heat later. Refuse: nothing. Existing machinery — read
`DeskCalls` first, it already rolls outcomes after you choose.

**Assets:** one rig (Studio).

---

### 6.11 THE HELICOPTER — tier 1, Fortune (`cosmetic`)
An offscreen crash. Rotor sound, an impact, then the office lights flicker. Ten
seconds later the boss walks in from the lift, dishevelled, crosses the floor and
sits down. Never mentioned again.

**Assets:** one rig with a messed-up variant (Studio), two sounds (Creator Store).

---

### 6.12 THE FBI BOAT — tier 0, RUN ENDING
Not a mid-run event. When a run ends in `COLLAPSE` **with high Heat**, replace the
collapse card with a boat. That is the ending.

`Round:_collapse()` already fires `RunSummary` and `Alerts` renders the card;
there is now also a `CASHOUT` ending to match against. Read the
`## The run lane, part 1` entry in `docs/notes/ISSUES.md` — both endings are deliberately the
same shape and there is exactly one `survived` flag distinguishing them. Add a
third rendering, do not add a third code path.

**Assets:** a boat (**Blender**), water (Roblox terrain or a plane + texture),
two FBI rigs (Studio — reuse `SET_Officer` recoloured).

---

### DROPPED
- ~~THE LAMBO~~ — the joke was blocking the lift. Players cannot ride the lift and
  blocking it would block the arrest entrance. Dead.
- ~~Dwarf tossing~~ — replaced by **THE INTERNS**, already built and shipped. The
  office chaos is the funny part; the version where the joke is that small people
  are objects to be thrown is not. Interns are a target that can take it.

---

## 7. ASSET PRODUCTION — which tool for what

**The rule that decides it: anything that must WALK has to be a Humanoid rig, and
Humanoid rigs are built in Studio.** Props are modelled elsewhere and imported.

### Studio MCP (`execute_luau`, `Edit` datamodel) — ALL RIGS
Every character. There are four worked examples in `ServerStorage.SetPieces`
already; copy the approach.

The gotchas, all of which have already cost time here:
- `HumanoidDescription.HeightScale` **does not apply** in Edit mode. Rigs come out
  at the default 5.18 studs. Use `Model:ScaleTo(target / 5.18)` — it scales
  Motor6D and weld offsets correctly.
- Player characters measure **6.27 studs**. The existing NPCs are 6.95 to match
  `COP_Officer`, which predates that measurement. Match the NPCs, not the players,
  for consistency.
- Accessories: weld with an explicit `Weld` and a `C0` computed at build time
  (`part0.CFrame:Inverse() * part1.CFrame`). A `WeldConstraint` records its offset
  when it *becomes active*, which for a model sitting in ServerStorage is the
  wrong moment.
- Set `Massless = true`, `CanCollide = false`, `CanQuery = false` on every
  accessory.
- Kill the `Animate` LocalScript and the `Body Colors` object.

### Cube 3D (`mcp__Roblox_Studio__generate_mesh`, `generate_procedural_model`) — PROPS
Best for recognisable single objects: the pen, the goldfish bowl, the flamingo,
the sunglasses, instruments, rollerblades, cash bundles. Fast, and the owner is
explicitly happy with generated assets.

Check the result's part count and bounding box before using it. Scale against a
measured reference in the room, never by eye — the desk top is at **y = 3.200**,
the floor at **y = 0**.

### Blender — THE TWO THAT DESERVE IT
The **chimp** and the **boat**. Organic and hero-shot respectively; both are the
centrepiece of their moment and both will look generated if they are generated.
Everything else should not go near Blender.

### Textures and audio
- `python assets/textures/make_textures.py` generates ALL the 2D art — the
  currency (loose bills *and* banded-bundle faces) and the wall certificates —
  and writes its own contact sheets (`_BILLS.png`, `_BUNDLES.png`,
  `_TEXTURES.png`). Ids go in `src/shared/Textures.luau`.
  The loop is: edit the generator → re-run it → serve `assets/textures/` over
  HTTP (`python -m http.server 8731` from that folder) → upload → update ids.
- **Two kinds of cash art, and picking the wrong one is the easy mistake.**
  `Textures.Bills` is a single loose note, for money in the air — the money gun
  only. `Textures.Bundles` is the top note of a banded brick with a printed
  currency strap, for everything static. Which prop gets which is decided by
  GEOMETRY, not taste: any mesh that already carries modelled strap geometry
  (`CSK_BandStrap`, `CSK_BrickWrap`) takes the plain bill, or the printed strap
  crosses the real one at whatever angle the decal lands.
  `Textures.CashFaces` is the map and explains every choice;
  `Textures.applyCash(root)` does the dressing in one Edit-mode pass, the same
  shape as `PropColors.apply`.
- Audio: `mcp__Roblox_Studio__search_asset` with `assetType: "Audio"`,
  `scope: "creator_store"`, `priceFilter: "free"`. **Verify every id loads before
  committing it** — `ContentProvider:PreloadAsync` and check `IsLoaded` and
  `TimeLength`. A dead id is silent, and silence reads as "not implemented yet"
  rather than as a bug. Record the measured length next to the id; see
  `InteractDefs.SOUNDS` for the format.

---


---

## 7b. CORRECTION TO §7 — Cube 3D is dead here, everything is Blender

**§7 above is stale and following it will waste a day.** It routes the pen, the
goldfish bowl, the flamingo, the sunglasses, the instruments and the cash
bundles through Cube 3D (`generate_mesh` / `generate_procedural_model`).
`assets/ASSETS.md` has recorded since Batch 1 that Cube 3D **fails server-side
in this project** — `Failed to fetch image for model generation` — and that
Blender is the only pipeline. It is also the better one: exact geometry, real
bevels, and a colour map generated from the actual materials.

Every prop in Batch 6 was built in Blender. One script per asset in
`assets/blender/props/`, `assets/ASSETS.md` explains the loop.

The rest of §7 still holds: **rigs are built in Studio, in the `Edit`
datamodel**, and audio ids must be verified to load before they are committed.

---

## 8. INVENT MORE — the brief

The owner wants more than the twelve above, and more insane. Her inspirations,
verbatim: the cash-taped-to-the-body smuggling run, the pool party, the office
dwarf-tossing, "the dad coming in and barging and asking what are you doing", and
**"We need Trump to have an announcement or two."**

Unmined film beats worth building:
- **Sell the fish.** "We don't eat until we close." A fish appears on every desk
  and stays until somebody closes a trade.
- **The Steve Madden IPO.** A new ticker appears mid-run for one day only.
- **The yacht in the storm.** The whole office tilts a few degrees.
- **Throwing money out the window at the regulators.** Ties directly to the money
  gun, which already exists and already sprays.
- **The tape recorder.** Someone on the floor is wired. Nobody knows who. Heat
  climbs faster for the rest of the day and nothing says why until it ends.
- **The Swiss vault.** A brief interactable that hides Bank from the quota audit.
- **The chant, escalated.** A second, longer version late in a run.
- **The boat-shoe salesman.** Somebody tries to sell the floor something stupid.

Three tests before you build anything:
1. **Does it walk into the room?** A banner is not an event. If the only artifact
   is text, it belongs in News, not here.
2. **Does it cost the player something, give them something, or neither?**
   "Neither" is a legitimate and often the best answer — the chimp is the model.
   But know which one it is before you start.
3. **Would four friends on a voice call say something out loud when it happens?**
   If not, it is not funny enough yet. That is the whole product.

---

## 8b. MORE EVENTS — proposed, not built

Written against the three tests in §8. Each one says which pipeline it uses,
what tier it wants, and **what it costs to build** — because the cheapest good
event beats an expensive one that never gets made.

Ordered by ratio of laugh to work. **The first five need no new assets at all.**

---

### 8b.1 THE BULL IS GONE — tier 0, Fortune (`cosmetic`) — NO NEW ASSETS
For one whole day, `BUL_BullStatue` is not there. Bare plinth. The lobby
centrepiece of a Wall Street office, missing, and **not one line of copy
anywhere acknowledges it**. It is back the next morning.

Free. It is a `Transparency`/parent swap on a model that already exists. The
only rule is that nothing — no banner, no headline, no news post — may ever
mention it. If a player says "wait, where's the bull" out loud on the call, the
event has worked perfectly and the game never admits it happened.

*Test 3 is the whole design. Build this one first.*

---

### 8b.2 HE FORGOT HIS UMBRELLA — tier 0, `SetPieces` — NO NEW ASSETS
Thirty to sixty seconds after `SEC_Agent` leaves, he comes **back**. Walks to
the same spot, looks at the floor for two seconds, picks up nothing, and
leaves again.

A callback is funnier than a new joke and costs a fraction as much: it reuses
the rig, the walk, the arrive/depart, the lot. Chain it off the existing
`FORTUNE_SEC_LOBBY` finishing rather than rolling it independently, so it can
only ever happen *after* the thing it is calling back to.

It should also interact with **THE WIRE (§6.1)**: if the courier is crossing
when he returns, she is caught. §6.1 already checks `self.scene == "SEC"`.

---

### 8b.3 THE LIFT IS OUT OF ORDER — tier 0, Fortune (`cosmetic`) — NO NEW ASSETS
A sign goes on the lift doors. For the rest of the day **no visitor event can
fire**. No SEC agent, no officers, no interns, no chimp.

An event whose entire content is the *absence* of events. The floor goes quiet
and stays quiet, and the quiet is the joke — it makes every other day feel
busier by contrast, and it gives the day-ramp somewhere gentle to sit. It is
also the only lever in the system that can deliberately make a day boring,
which is a real tuning tool as well as a gag.

Implementation: a flag `SetPieces` checks in `_begin`. Watch the rule in §5 —
the lift is the arrest entrance, and **an arrest must still win**. Arrests
ignore the sign. That is funnier anyway.

---

### 8b.4 THE STANDING OVATION — tier 0, REACTIVE — NO NEW ASSETS
Not scheduled. When any player closes a trade above some threshold, every
intern currently on the floor **stops, turns to face them, and applauds for
three seconds**, then goes back to causing chaos.

Nothing in this game currently reacts to what a player does. Every piece of
comedy in the slate is something that happens *at* the players on a timer. This
is the first one that happens *because* of them, and that difference is worth
more than any single new set piece. It also makes the interns — already built —
do double duty.

Hook it off the same place `Trade` announces a close. Rate-limit it hard: once
per day, or it stops being an event and becomes a feature.

---

### 8b.5 THE QUOTA BOARD LIES — tier 0, client — NO NEW ASSETS
For twelve seconds `QTA_Screen` shows a number that is obviously, cheerfully
wrong — `$1`, or `$999,999,999`, or `£` — then silently corrects itself.
Trading is unaffected; the real quota never moved.

Cheap, purely cosmetic, and lands hardest on the exact surface the whole team
is already staring at. Must be display-only, for the same reason QUAALUDE HOUR
(§6.3) is display-only: the numbers you are judged on have to stay honest.

---

### 8b.6 THE WINDOW CLEANERS — tier 0, `SetPieces` + one prop
A cradle descends past the windows. Two cleaners on it. They do not clean
anything. They **watch you trade**. They stay for forty seconds. They go back
up.

Nothing in the game currently uses the window wall, and the floor-to-ceiling
glass is the most expensive-looking thing in the room. Being watched while you
work is also thematically exactly right for a game whose other pillar is Heat.

**Assets:** a cradle (Blender — a platform, two cables, a rail; genuinely easy),
two rigs (Studio, recolour `SET_Officer` into overalls).

---

### 8b.7 THE YACHT IN THE STORM — tier 1, client — promoted from §8
The whole office tilts a few degrees and rolls, slowly, for twenty seconds.
Nothing else changes. You can still trade; you just have to do it on a boat.

This was already in §8 and deserves promoting: it is a camera-roll plus a
little horizon tilt on the world UI, it needs **no assets at all**, and it is
physically the most disorienting thing the game could do to four people on a
voice call. Pair it with a distant creaking sound.

Tier 1 rather than 0 because motion is genuinely unpleasant for some players —
**it needs a comfort toggle**, and it must never stack with QUAALUDE HOUR.

---

### 8b.8 THE BIRTHDAY — tier 0, Fortune + interactable — one prop
A cake appears on a random desk with a ProximityPrompt: **SING**. If **all
four** players use it within fifteen seconds, everybody gets a small Bank
credit. If nobody does, the banner at the end reads, in full:

> NOBODY SANG.

The second event in the whole slate that rewards being in the room together
(after THE CHANT, §6.5), and the first that requires *all four*. A co-op game
needs more than one of these. The failure copy is the funnier outcome and
should not be softened.

**Assets:** a cake (Blender, trivial — three tiers, icing, candles).

---

### 8b.9 THE SHREDDER — tier 1, Fortune (`heatDown`) — no new props
A man in a suit wheels a bin to `SHR_Shredder` — which already exists — and
shreds for twenty seconds. Heat goes **down**. Nobody says what was in the bin.

Mechanically it is the `heatDown` kind that already exists, so the code is a
row in a table. What it buys is the first event that makes the office look
*guilty* rather than unlucky, which is the tone the Heat system has always
wanted and never had a picture of.

**Assets:** one rig (Studio), one wheelie bin (Blender, trivial).

---

### 8b.10 THE COFFEE TRAY — tier 0, `SetPieces` — NO NEW ASSETS (nearly)
One intern walks the full length of the floor, very slowly, carrying a tray of
coffees. If any player touches them, they drop it. Nothing happens either way —
no money, no Heat, no banner if they make it.

The only event in the slate where the comedy is authored by the *players*
deciding whether to be cruel. Four friends on a call will absolutely discuss
this for the entire twenty seconds it takes to cross the room.

**Assets:** a tray with four cups (Blender, trivial); the intern rig exists.

---

### 8b.11 THE VENDING MACHINE — tier 0, interactable — no new props
`VM_VendingMachine` exists and does nothing. Give it a prompt. It costs a
trivial amount. Roughly two times in three it takes the money and gives nothing,
and the banner says so, deadpan. Occasionally it gives two.

The cheapest ongoing comedy in the building, available every single day rather
than on a 1.2-per-day roll, and it turns a piece of set dressing into a thing
people talk about. It is also a tiny, safe, honest slot machine that teaches
variance without touching the market.

---

### 8b.12 THE LEAVING DO — tier 0, RUN ENDING — pairs with §6.12
§6.12 gives `COLLAPSE` + high Heat its own ending. `CASHOUT` should get one
too, and it should be the same shape: not a card, a **scene**. The office
throws a party. The interns are there. Somebody has put the sunglasses on the
bull — reusing `SUN_Sunglasses`, already built.

Both endings then walk into the room instead of rendering a summary, and per
§6.12 that is *one* rendering added, not a third code path. The `survived` flag
already distinguishes them.

---

### Two that were considered and dropped

- ~~THE FIRE DRILL~~ — a man with a clipboard stands by the lift and nothing
  happens. It is the SEC agent again with a different hat. The slate already has
  two "official visitor stands and judges you" events; a third is a pattern, not
  a joke.
- ~~CASUAL FRIDAY~~ — every NPC arrives in shorts for a day. Lovely, but it
  needs a second costume variant of every rig in the game to land at all, which
  is more rig work than the entire rest of this list combined.

---

### If only three of these get built

**8b.1 THE BULL IS GONE**, **8b.4 THE STANDING OVATION**, **8b.7 THE YACHT IN
THE STORM**. Between them: zero new assets, one reactive event, one that makes
the room quiet and one that makes it move — and all three pass test 3 louder
than anything currently in the game.

---


---

## 8c. THE SECOND SLATE — what "funny" actually means here

Andrew, 2026-09-27, on the first slate: *"some of that stuff is kind of
corny… a marching band walking in. Or goldfish. That was a bit on the corny
side. We could still add them. But like, funny stuff. Come on."* And: *"this is
supposed to be a friend game… you have fun trading, come on."*

She also named the two she liked: **SELL ME THIS PEN** and **THE CHIMP**.

### The filter, derived from what she liked and what she didn't

Put the four side by side and the rule falls out.

| | |
|---|---|
| **Sell Me This Pen** ✅ | the four of you race each other |
| **The Chimp** ✅ | absurd, unexplained, gone before you can ask |
| **The Marching Band** ❌ | a charming scene happens near you |
| **The Goldfish** ❌ | a charming scene happens near you |

**An event is funny here if it happens TO the players and they have to react to
each other, or if it is so stupid it needs no setup. It is corny if it is
theatre you stand and watch politely.** The band and the goldfish are both
well-made vignettes that the players have no part in. That is the whole
difference, and it is the test to apply before building anything below.

The corollary is that the funniest events are usually **cheap**. A vignette
needs rigs, instruments and a soundtrack. "One of you has lost their trousers"
needs nothing.

---

### 8c.1 THE BATHROOM SITUATION — tier 1, Fortune + News
Something has happened in the bathroom. A cone and a hand-written sign go on
the door, and it is **shut for the rest of the day**.

That is not cosmetic. The bathroom holds the **toilet newspaper**, one of the
three surfaces News posts to — so closing it takes an information channel off
the floor until tomorrow. A third-grade joke with a real signal cost attached.

Then, twenty seconds later, a second banner. No evidence, no appeal:

> IT WAS [PLAYERNAME].

The joke lands twice and the second one is aimed at a friend.

**Assets:** a cone and a sign. Trivial.

---

### 8c.2 THE WET FLOOR — tier 0, cosmetic + client physics
A cleaner mops the floor and leaves the sign out. For twenty seconds everybody's
friction drops and you **slide**. You can still trade. You just cannot stop
walking, and neither can anyone else.

Physical comedy is the most reliable thing in Roblox and this is about fifteen
lines of it. Four people sliding into each other while trying to get back to
their desks is the definition of test three.

**Assets:** mop, bucket, wet-floor sign.

---

### 8c.3 TROUSERS — tier 0, cosmetic
One random player's character loses their trousers. For the rest of the day.

No effect. No explanation. Never mentioned again in any copy. The other three
can see.

This is the purest form of the chimp rule, except it is aimed at somebody
specific, which is what makes it better than the chimp.

**Assets:** none.

---

### 8c.4 THE COFFEE RUN — tier 1, Fortune + interactable
A prompt by the lift: **SOMEBODY HAS TO GO.**

Whoever takes it is locked out of trading for fifteen seconds. When they get
back, **everyone else** gets a bank bonus — the person who went gets nothing.
If nobody goes within thirty seconds the whole floor takes a small Heat hit for
being ungrateful.

The best co-op shape on either slate: someone has to take one for the team, the
reward goes to the people who didn't, and they will argue about it out loud for
the full thirty seconds.

**Assets:** a tray of coffees.

---

### 8c.5 THE MONEY GUN GOES OFF BY ITSELF — tier 1, `bank`
The money gun starts firing in the middle of the floor with nobody holding it,
and it is spraying **your bank**. It costs a trickle per second until a player
walks over and picks it up.

Uses a toy that already exists, creates a race with a running meter, and the
solution is "one of you get up", which is exactly the kind of thing four people
on a call will not do promptly.

**Assets:** none.

---

### 8c.6 FORTY PIZZAS — tier 1, `bank`
Nobody ordered them. Boxes stack up on every desk. The bank is charged.
The blurb, in full:

> THE ORDER WAS PLACED FROM THIS FLOOR.

Deadpan, plausible, and the implication is that one of you did it.

**Assets:** a pizza box.

---

### 8c.7 THE LIGHTS — tier 1, cosmetic + client
Office lights cut for eight seconds. The terminals still glow, so you can trade
— you just cannot see the room, or anyone in it, or what anybody is doing.

Worth building early for a reason beyond itself: it is **cover**. An event that
fires during the blackout (the courier crossing, the short people) is funnier
than the same event in daylight.

**Assets:** none.

---

### 8c.8 THE CHAIR THIEF — tier 0, cosmetic
One of the short people sits in a player's chair. That player cannot sit down.
It will not move for twenty-five seconds. It makes eye contact.

Petty, personal, costs nothing, and the rig already exists.

**Assets:** none.

---

### 8c.9 THE BULL HAS BEEN INTERFERED WITH — tier 0, cosmetic
Somebody has put sunglasses on the bull. Or a tie. Or a traffic cone.

It stays there all day. Nothing in any banner, headline or blurb ever refers to
it. Reuses `SUN_Sunglasses`, which is already built and already measured to the
bull's face.

Pairs with **8b.1 THE BULL IS GONE** — one day it is wearing something, another
day it is not there at all, and the game never once acknowledges either.

**Assets:** a tie and a cone. Trivial.

---

### 8c.10 HE'S BACK — tier 0, cosmetic
The chimp returns later the same day. It is wearing a tie now.

Nobody comments on the tie either.

Callbacks are funnier than new jokes and cost a fraction as much — the rig, the
skates and the glide are all built. This is one extra accessory and a second
trigger.

**Assets:** a tie (shared with 8c.9).

---

### 8c.11 THE SHORT PEOPLE — NOT a new event. A fix to one that shipped.

Andrew, repeatedly, and most recently: *"there's no short people, I keep
telling you… short little Roblox people walking around, and causing some chaos,
like flipping desks and stuff. Does it do anything? It just makes it
disruptive."*

**They are built and they are in the game.** `INT_Intern`, 2.35 studs against a
6.27-stud player, oversized head, shirt and tie, up to eight at once, fired by
`INTERN_SWARM`. See them right now:

```lua
game:GetService("ServerStorage").BS_Debug:Invoke("setPieces", "interns", 8, 20)
```

So why does the floor read as having no short people on it? Two reasons, both
in `SetPieces:interns`:

1. **`CanCollide = false` on every part.** The comment says it: *"they get
   underfoot visually, never physically."* They pass through players, chairs,
   desks and each other.
2. **They walk to random floor points.** `_roamPoint()` picks any spot in a
   measured box every ~1.6 seconds. They are not going anywhere. They are
   jogging.

Together that makes them **ghosts that jog**. Everything Andrew actually
asked for — the chaos, the flipping, the disruption — is the part that was left
out, and the swarm is otherwise finished.

**The fix, and the line to hold while fixing it.** Keep them non-colliding
against *players*: the original call was right, and four people being shoved off
their chairs by eight interns is not funny twice. Let them act on **furniture**
instead, which is disruptive without taking anybody's controls away:

- walk to a chair and **tip it over** (it rights itself on the bell)
- walk to a desk and **knock the monitor dark** for four seconds — costs tempo,
  costs no money
- kick the bin over; scatter the papers
- take the pen off a desk during SELL ME THIS PEN and run away with it

Target selection changes from `_roamPoint()` to "pick a prop, go to it, do the
thing, pick another". That one change is the difference between scenery and the
event she has asked for three times.

---

### What this does to the roll — the decision is now forced

§8 and §8b already flagged that cosmetic events dilute the blessing pool.
With this slate it stops being a judgement call:

```
blessing pool today            6, of which 1 cosmetic   17% land as nothing
+ first slate                  9, of which 4 cosmetic   44%
+ this slate                  15, of which 9 cosmetic   60%
```

Three fortune events in a typical five-day Broker run, and six times in ten one
of them now does nothing. The comedy would be eating the generosity and nobody
would be able to say why the game felt stingier.

**Cosmetics need their own roll.** A separate budget that fires independently,
ignores the good/curse coin flip, and never displaces a Fortune event — the same
reasoning that already puts the interns outside the scene lock. Two independent
knobs. Build this before adding a single cosmetic row, not after.

### One spec change to the first slate
**THE WIRE (§6.1) should add Heat, not just money.** Andrew: *"the wire one
should probably add some heat and stuff like that."* Correct, and it fixes a
hole — smuggling cash through your own office for a payout with no downside is
the one event in the slate that is pure upside for doing crime. Getting the wire
through adds Heat; getting *caught* adds a lot more, on top of the doubled cost.

---

## 9. VERIFICATION

The client executor runs in a **different Lua VM** from the game, so `require()`
there gets a fresh module table. To read live client state, inject a LocalScript
into `PlayerGui` that writes its answer into a `StringValue` you then read — that
injected script *can* `require()` the real module instance at
`Players.LocalPlayer.PlayerScripts.Client.UI.<name>` and gets the same cached
table the game is using. Clean both instances up afterwards.

There is a Studio-only debug hook at `ServerStorage.BS_Debug`, a BindableFunction
created by `Main.server.luau`:

```lua
local hook = game:GetService("ServerStorage").BS_Debug
hook:Invoke("round", "startRun", { "Tester" }, "Broker")
hook:Invoke("round", "_beginTrading")
hook:Invoke("setPieces", "onPhase", Config.PHASE.TRADING)
hook:Invoke("fortune", "trigger", "YOUR_EVENT_ID")
hook:Invoke("setPieces", "interns", 6, 14)
hook:Invoke("round", "__get", "day")        -- read a field
```

Exposed: `fortune, calls, trade, bank, round, market, heat, news, setPieces,
events`. Add yours to the `svc` table in `Main.server.luau` if you need it.

**BindableFunction deep-copies tables across the boundary** — a table you get back
is a snapshot, not a live reference. Sampling `model.state` through it will read
frozen values forever. Poll through a method instead.

**Done looks like:** the event fires from the debug hook; the set piece spawns,
acts and leaves; nothing is left on the floor after the closing bell; the console
shows `all classified`; every label measures ≥14px; and a dated entry lands in
`docs/notes/ISSUES.md`.

---

## 10. One bug to fix on the way past

`Fortune` and `SetPieces` both name a field and a method the same thing in at
least one place — `self.interns` (array) vs `SetPieces:interns()` (method) shadowed
through the metatable and surfaced as `Main:199: attempt to call a table value`.
It is fixed there (`internsOut`), but it is an easy trap to re-introduce. If you
get "attempt to call a table value" pointing at the debug hook, this is why.

Also: **Luau rejects a statement beginning with `(` directly after a line ending
in `)`** — ambiguous syntax. It takes the whole server down and the only
client-visible symptom is `Infinite yield on ReplicatedStorage.Remotes`, which
points nowhere near the cause. Assign to a local rather than writing
`(x :: any):method()` at the start of a line.
