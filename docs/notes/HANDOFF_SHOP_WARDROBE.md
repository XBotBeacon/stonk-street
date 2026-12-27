# HANDOFF — THE SHOP / CATALOGUE / WARDROBE LANE

**Paste this whole file into the new chat.** It is written to be enough on its
own. You should not need to read the rest of the repo to start, and you should
not try — `docs/notes/ISSUES.md` is 4,700 lines.

Last worked: 2026-09-28. Written by the lane that built it.

---

## 0. What this lane is

STONK STREET (internal name BrokeStreet) is a Roblox co-op
Wolf-of-Wall-Street trading game. Four players share ONE bank account and trade
leveraged assets in five-minute days against a rising quota.

**This lane owns everything you can buy and everything you can wear.** Three
currencies, two shops, thirty cosmetics, eight equip slots, and a Robux tier
that is fully built and deliberately switched off.

- Root: `C:\Users\you\OneDrive\Desktop\brokeStreet`
- Studio place: **"Broke Street"**, placeId `75778569375588`
- Owner: **Andrew**. PG-13 throughout, no exceptions.

Andrew's framing for the whole project, and it applies here more than
anywhere:

> "This is Wolf of Wall Street after all. It isn't just like a funny Roblox
> game, it IS the funny Roblox game... the comedic aspect is the whole point
> people want to click on the game anyway."

And her brief for this lane specifically:

> "We have a bunch of not enough friction going on right now. Add some more
> friction to my life. I mean, that doesn't mean mess up. I mean, just like add
> more stuff... it's Wolf of Wall Street after all. Like, try to figure some
> fun stuff to add. Like, some LARPing stuff."

**The situation is the joke.** Never a joke about the joke. "It is not doing
well. Nobody has claimed it" is funny because it is a true sentence about a
plant. Read `Config.COSMETICS` before writing any new copy.

---

## 1. FOUR RULES. The first two will waste your whole session.

### 1.1 🔴 THE ROJO PLUGIN DROPS ITS CONNECTION EVERY TIME PLAY STARTS

Measured independently by two lanes. `rojo serve` keeps answering on 34890 all
session; the **Studio plugin disconnects when Play begins and does not come
back on Stop.** Everything you edit after that sits on disk and never reaches
the place.

It is a silent failure with a misleading symptom: the playtest runs the OLD
module and behaves plausibly, so it reads as *"my change did not work"* rather
than *"my change is not there"*. It has cost at least two full test cycles
across two lanes, and on my last session **28 of 51 files were stale** — most
of them other lanes' work, not mine.

**The check, before trusting any playtest result.** In Edit:

```lua
for _, d in ipairs(game:GetService("ServerScriptService"):GetDescendants()) do
    if d.Name == "Wardrobe" then print(#d.Source) end
end
```

Compare against `wc -c src/server/Services/Wardrobe.luau`. **The file on disk
is always the truth** — the table below is only a snapshot taken 2026-09-29 to
let you spot a badly stale place at a glance, and it goes out of date the
moment anybody edits one of these. Trust `wc -c`, not this table.

| file | bytes |
|---|---|
| `src/shared/Config.luau` | 117,324 |
| `src/server/Services/Wardrobe.luau` | 39,715 |
| `src/server/Services/SetPieces.luau` | 43,206 |
| `src/client/UI/ShopKit.luau` | 36,356 |
| `src/client/UI/DeskShop.luau` | 22,699 |

**Working order: connect → edit → confirm the sync landed → playtest →
RECONNECT → next edit.**

`rojo serve` was **not running** as of 2026-09-29. Start it with `rojo serve`
in the repo root (it reads `servePort` 34890 from `default.project.json`), then
connect the plugin.

**If the plugin will not stay connected**, there is a workaround that does not
involve hand-editing code in Studio — which the workflow rule forbids because
it causes drift. Serve the repo and have Studio pull each file byte-for-byte:

```bash
python -m http.server 8777 --bind 127.0.0.1    # from the repo root
```

Then in Edit: set `HttpService.HttpEnabled = true`, `GetAsync` each file and
assign `.Source`. Because the bytes come from disk it is a true resync and the
plugin's own sync is a no-op when it returns. **Put `HttpEnabled` back to
`false` and stop the server afterwards.** A worked version of this, including
a path→instance manifest generator, is in the 2026-09-28 ISSUES entries.

### 1.2 🔴 A STUDIO PLAYTEST WRITES TO THE REAL DATASTORE

`Save` reports `backing store LIVE` in Studio and it means it. Cash, cosmetics,
redeemed codes, run history and **both leaderboards** persist across sessions
into Andrew's actual account.

I learned this by wrecking it: verification bought seven cosmetics, burned two
codes, injected $360,000 and wrote two fake runs into her history. There was no
way back, so there is now:

| method | scope | use when |
|---|---|---|
| `Save:devReset(plr, cash)` | wipes cosmetics, equipped, redeemed; sets cash | after a shop or wardrobe test |
| `Save:devDropRuns(plr, n)` | drops the N newest history entries and **recomputes** stats from what survives; re-pushes both boards | after anything that calls `awardRun` |

Both are Studio-only, guarded on `RunService:IsStudio()` rather than a flag,
because a flag can ship true by accident and these wipe purchases. No remote,
no client path. Reachable from `ServerStorage.BS_Debug`.

**Before a probe mutates a profile, know which one of those puts it back.**
`devDropRuns` recomputes rather than subtracting, on purpose — hand-patching
the numbers is how you get a profile that disagrees with itself.

### 1.3 Do not edit `Config.luau` in place
Append at the end, or use `table.insert` / direct key assignment on existing
tables. Several lanes work in that file. There are many precedent blocks at the
bottom; copy the nearest one.

### 1.4 Measure, never look
`screen_capture` times out essentially always — `RenderStepped` never fires when
Studio is driven through the MCP, so there is no frame to capture. Read sizes,
positions and `TextBounds.Y` back out of the datamodel. Probe on `Heartbeat`.

---

## 2. THE 14px FLOOR — two facts, and a conversion you will get wrong

Andrew's hard rule: **nothing under 14px** at a 1393x841 window. Grey the
*label*, never the *value*. Six separate sub-14px bugs have been found in this
project by measuring and every one was invisible to reading the code.

Two facts nobody had written down until this lane measured them:

1. **`TextBounds.Y` == `TextSize` exactly**, on all four faces this game uses
   (Oswald Bold/Medium, RobotoMono Bold, Gotham). Verified 13 through 18.
2. **`TextBounds.Y` INCLUDES the canvas `UIScale`.** The same TextSize-13 label
   reports 13.00 at scale 1.0, **12.00** at 0.947 and **14.00** at 1.1066.

Her window is 1393x841 and the menu canvas is 760 logical, so her scale is
841/760 = **1.1066** — which means a `TextSize = 13` label measures **exactly
14.00px** for her. That is how `Menu.TYPE.MICRO = 13` was calibrated, and it
passes with nothing to spare.

**It also means a measurement taken in the headless Studio window is not
comparable to hers.** That window runs 800x600, scale 0.947, so:

```lua
local FACTOR = (841 / 760) / canvas:FindFirstChildWhichIsA("UIScale").Scale
local realPx = label.TextBounds.Y * FACTOR
```

My first audit multiplied by `841/760` instead and understated every number on
the page. Nothing in `ShopKit` is 13 — the small roles are 14 (15.1px for her)
so there is one point of headroom.

Current state, measured live:

| | text objects | min at 1393x841 | under 14px | overflowing |
|---|---|---|---|---|
| menu shop | 261 | **15.18px** | 0 | 0 |
| desk shop | 96 | **14.75px** | 0 | 0 |

---

## 3. What exists, in one page

> **STALE IN PLACES (noted 2026-10-04, L2).** Since this was written: the four
> stunts deliver (Services/Stunts), Purchases / ProcessReceipt are built and
> PASS_CHANT delivers, the bail button and the desk-shop stock counts exist.
> Still true: the six clean shop items are locked, and every Robux id is 0.
> The current list is `docs/notes/OPEN_ITEMS.md` (A1, A15, B26-B29, D12).

### Three currencies, and mixing them up is a design failure
`DESIGN.md` §3 keeps them strictly separate and §10a makes it the compliance
boundary too.

| | what | where |
|---|---|---|
| **Bank** | the party's shared pool, resets every run | `Bank.luau`, spent in the DESK shop |
| **Cash** | personal, persistent, earned by surviving days | `Save.luau`, spent in the MENU shop |
| **Robux** | real money | `Config.ROBUX`, every id currently `0` |

**Robux never buys anything Cash can buy** and **Cash is never purchasable.**
The second is load-bearing: the moment Cash has a Robux price, every Cash
purchase becomes a Robux purchase and the split is decorative.

### Two shops, one card format

| | file | money | notes |
|---|---|---|---|
| MENU shop | `Menu:_buildShop` | Cash | reachable from the title rail and from inside a lobby — the same screen from two entry points, which is why it can feel like two |
| DESK shop | `UI/DeskShop.luau` | **Bank** | the 75-second `SHOP` phase between days |

**The desk shop did not exist until 2026-09-27.** `Config.PHASE_DURATION.SHOP`
has been 75 seconds since the phase was written, `Alerts` has been announcing
**THE SHOP IS OPEN** for just as long, `Shop.luau` was 420 working lines — and
a grep of `src/client/` for `ShopRequest` / `ShopUpdate` / `ShopPurchase`
returned nothing. Seventy-five seconds a day of a finished service with no way
in.

Both draw from **`UI/ShopKit.luau`**. Format taken from
`reference/shop_format/` (three screenshots of Andrew's own earlier game,
with `SHOP_FORMAT.md` beside them listing what to take and what not to):

- title top-left and oversized, art left, description **right-aligned**, action
  bottom-right — so thirty cards scan as fast as two
- **the state lives in the action slot.** `OWNED` replaces the price chip at the
  same size in the same place. Nothing moves, nothing greys out
- price chips always name their currency
- bundles show contents as tiles, not a comma list
- halftone and dashed hatch at ~8-12%, and a 20-second navy→gold gradient sweep
  on the banner. All of it behind `ShopKit.TEXTURE = false`

**Not taken:** the stud texture, the tildes, cartoon outlines, rainbow category
colour. Green and red are taken in this game — they mean up and down
(`DESIGN_SYSTEM` §2) — so cards are navy, gold is the only accent, and green
appears on owned states alone.

### Slots are the friction mechanism
`Save:equip` keys `profile.equipped` by the item's `kind`, **one per kind**, and
toggles. So `kind` is a SLOT. A fully kitted player is flexing eight things at
once and had to choose within every one.

| slot | shop label | items | delivery |
|---|---|---|---|
| `tool` | IN YOUR HAND | 5 | `Interactables` |
| `outfit` | THE SUIT | 2 | `Wardrobe` (worn) |
| `accessory` | WORN | 4 | `Wardrobe` (worn) |
| `flair` | THE NAMEPLATE | 2 | `Wardrobe` (worn) |
| `desk` | ON YOUR DESK | 6 | `Wardrobe` (desk) |
| `shelf` | BEHIND YOU | 4 | `Wardrobe` (desk) |
| `floor` | BESIDE THE DESK | 3 | `Wardrobe` (desk) |
| `stunt` | ONCE A DAY | 4 | **nothing — see §5** |

Add a slot to `Config.COSMETIC_SLOTS` and both shops pick it up; neither
hard-codes a list of kinds. An item whose slot is unknown lands in OTHER rather
than vanishing.

### `Services/Wardrobe.luau` — three delivery lanes
A slot says what you *chose*, not where the thing *goes*.

- **WORN** — an `Accessory` welded to the character, plus BodyColors for a
  suit. Rebuilt on every spawn, because a character is a new model.
- **DESK** — a prop at the station **you are sitting at**. There is no
  player-to-desk assignment anywhere in this game and inventing one would touch
  Party, Round and spawning for a cosmetic, so the binding is the chair. Sit
  down and your things are there; stand up and they are gone. Better read
  anyway — it is your desk while you are at it.
- **HELD** — not this module. `Interactables` builds and grants tools.

21 templates, all built from Parts, because no cosmetic mesh has ever been
uploaded. Colours come from `InteractDefs.COLOR`, which every other prop in the
building uses. A cosmetic with no builder **warns loudly at startup** — it would
otherwise be sold, marked owned and invisible forever, which is the exact bug
this service exists to fix.

### Codes
`Config.CODES` + `Save:redeemCode`. Cash only, **never random** (`DESIGN.md`
§10a rule 4 — a code is where that rule gets broken first), one per account,
case- and space-insensitive. "No such code" and "already used" are deliberately
different replies: one "that did not work" is the most annoying possible
answer, because the player cannot tell whether to keep trying.

### Six shop items are locked because they do nothing
`Config.SHOP_ITEM_LIVE`. All six *shady* items work; **every clean item is a
no-op**, verified by grep. The desk shop spends the shared Bank — the same pool
the quota is measured against — so a 22,000 no-op takes the party's money for
nothing. Shown and locked with the reason on the card, and `Shop:purchase`
refuses them server-side too, because a client lock is not a safety property.

### The Robux tier is built and inert
Five passes, one bundle, two dev products in `Config.ROBUX`. **Every id is 0**,
the same pattern as `Config.PLACES.GAME`, so nothing can be purchased until the
products exist. Rendered anyway, locked, chip reading `NOT YET` — hiding the
section until then would mean nobody ever sees the page the way it will ship.

A startup `assert` enforces that every Robux row states what it gives before
purchase, because a "mystery" button is a paid random item and that is the
highest-risk category there is.

---

## 4. Decisions that are Andrew's, already made. Do not quietly undo them.

- **No cash boost.** Asked for and withdrawn by her, twice: *"I think they'd be
  fine if it's just, like, cash boosts. But then also that kind of ruins the
  point of the game. So I, that's why I originally said no."* The proposal's
  §1.3 agrees for a second reason — a multiplier on `CASH_OVERFLOW_RATE` sells
  a stake in a chance-driven payout, which is the one thing here that is
  genuinely hard to defend. If it is ever revived, multiply the **flat**
  `CASH_PER_DAY` and never the overflow.
- **No admin abuse.** *"That's kind of corny."*
- **Ownership stays off.** `Config.ENFORCE_COSMETIC_OWNERSHIP = false`. The
  hook is wired and the whole path is exercised; flipping it is one line. What
  changes that day is tabled in `docs/notes/MONETIZATION_PROPOSAL.md` §4 — the money gun,
  cigar and champagne stop being in everybody's backpack.
- **Gamepasses plus cosmetic dev products**, not the Cash-multiplier pass.
- **The six clean items were not to be wired yet.** She said "we are proposing
  right now, integration is soon."

---

## 5. What to work on next, roughly in order

> **STALE (noted 2026-10-04, L2).** Done since: stunt delivery, the desk-shop
> stock counts, Purchases (built; still needs ids), the bail button. Still
> open and tracked in `docs/notes/OPEN_ITEMS.md`: the six clean items (A15 / D12),
> real Shirt/Pants (A11), the 38 icons (A10), ShopKit's narrow ramp (B23).
> Work from OPEN_ITEMS, not from this list.

### 🔴 Get Rojo reconnected, and consider making staleness loud
§1.1. Nothing else on this list is worth starting until a playtest is known to
be running current code. A one-line build stamp printed at startup — a byte
count or a hash of `Config.Source` — would turn the silent failure into an
announcement. That is a small job with a very high payoff for every lane.

### 🟠 The six clean shop items — her call, then ~an afternoon
`docs/notes/MONETIZATION_PROPOSAL.md` §3.1 recommends **cutting two and wiring four**:

- **CUT `FAST_EXEC`** — it sells *"orders fill instantly, no confirm delay"* and
  **there is no confirm delay.** Shipping it means adding friction to every
  order so the fix can be sold.
- **CUT `BIG_STEPS`** — every stake step works today, so selling them means
  taking them away first.
- Wire `EXTRA_SLOT`, `INDICATORS`, `COFFEE` and a rescoped `SECOND_MONITOR`
  (pin your second asset to the physical desk screen rather than rebuilding the
  terminal).

Trade and Terminal read `Shop:has(...)`. Flip the row in
`Config.SHOP_ITEM_LIVE` as each consumer lands.

### 🟠 Stunt delivery — needs the events lane
Four items (`CONFETTI_CANNON`, `ENTOURAGE`, `LOBSTER_LUNCH`,
`PA_ANNOUNCEMENT`) are sold, equip, show `EQUIPPED`, and do nothing. They are
`SetPieces` scenes and **`SetPieces` belongs to the events lane** — see
`docs/notes/HANDOFF_EVENTS_2.md` (the current one; `docs/notes/HANDOFF_EVENTS.md` is the
original brief) and coordinate before touching it. Verified still
unwired as of 2026-09-29: no reference to any of the four outside `Config`.

### 🟠 The desk shop does not show consumable stock
`inventory[id].uses` has the number and the card has nowhere to put it —
`note` is set once at build time. Wants a note override on `ShopKit`'s `set`.
Worth doing before anybody plays a second day holding three insider tips with
no way to see it.

### 🟡 The suits want a real Shirt and Pants
They are BodyColors plus a lapel/tie accessory, because Roblox cannot dress a
character without uploaded clothing assets. It reads at floor distance. A real
pair is two asset ids and the accessory can stay. **Andrew has not looked at
this yet** — it is on her verify list.

### 🟡 The `shelf` slot has no shelf
Items sit on the desk's back-left corner. "Behind you" in the shop copy is
aspirational: there is no shelf in the station, and inventing wall geometry is
a Studio job in the `Edit` datamodel, not a runtime one.

### 🟡 38 placeholder icons
`docs/notes/ICON_BRIEF.md` — a house-style prompt block plus a subject line per icon,
ready to paste into an image generator. **Not blocking**: the placeholders are
a designed glyph system (a family per slot, varied by a hash of the item id),
not grey boxes. But they are **44% of the shop page's 1,314 instances**, and
each real icon replaces ~14 Frames with one `ImageLabel`, so this is a
performance win as well as an art one.

### ⚪ `Services/Purchases.luau` — blocked on ids
One `ProcessReceipt` for the whole game (it can only be set once and must be
idempotent — Roblox re-delivers until granted), cached
`UserOwnsGamePassAsync`. Dev products are prompted where the machine is, so the
receipt handler lives in the GAME place; gamepasses are bought in the MENU
place and `UserOwnsGamePassAsync` reads fine across both. Nothing exists yet
beyond the client-side prompt in `MenuController`. `docs/notes/MONETIZATION_PROPOSAL.md`
§2.4.

### ⚪ Bail still has no button
`Heat:bail(payerName)` works, is priced from `Config.BAIL_BASE`, and `Main`
accepts `{ action = "bail" }` on the trade remote. **Nothing in `src/client/`
mentions bail.** A teammate is in the cell and there is no way to pay. Small,
and it belongs here because it spends Bank.

### ⚪ `ShopKit` has no narrow type ramp
`Menu` drops MICRO to 12 on a narrow window; `ShopKit` has one column of sizes.
The canvas is calibrated for an 841-tall window and a much shorter one puts the
whole menu under 14px — pre-existing, not specific to the shop.

---

## 6. What only Andrew can do

1. **Reconnect the Rojo plugin**, and keep reconnecting after each playtest.
2. **Create the Robux products** in the Creator Dashboard for place
   `75778569375588` and send the ids. Nothing in `Config.ROBUX` can be tested —
   not even in Studio — until they exist.
3. **Look at it.** Everything in this lane was verified by measurement and
   almost none of it has been seen by a person. Her list, from the last
   session: do the suits read as suits · the cheque in hand · desk props at the
   right scale · whether the supercar's joke lands (the case must read as a
   museum piece and the car as a toy) · the 20-second banner gradient · and
   whether the desk shop feels like a decision or a scramble under a real
   75-second clock.
4. **Decide the clean-items question** in §5.

---

## 7. Where to look things up

| you want | read |
|---|---|
| why something is the way it is | `docs/notes/ISSUES.md`, newest headings first. The 2026-09-27 and 2026-09-28 entries are this lane |
| the monetization case and the open questions | `docs/notes/MONETIZATION_PROPOSAL.md` — opens with a status table of built vs. still hers |
| the shop card format, and what not to copy | `reference/shop_format/SHOP_FORMAT.md` |
| the icons, with prompts | `docs/notes/ICON_BRIEF.md` |
| the events lane (do not duplicate) | `docs/notes/HANDOFF_EVENTS_2.md`, then `docs/notes/HANDOFF_EVENTS.md` for the original slate |
| the project as a whole | `docs/notes/HANDOFF_CONTINUE.md` |
| colours, type, the 14px rule | `docs/DESIGN_SYSTEM.md` |
| tuning anything | `src/shared/Config.luau` — the comments carry the reasoning |

**Accessors for driving client singletons from a probe:** `Menu.get()`,
`DeskShop.get()`, `Phone.get()`, `Terminal.get()`.

⚠️ **The MCP executor's `require()` returns a FRESH module table**, so
`Menu.get()` is `nil` there. Inject a LocalScript into `PlayerGui` that
requires the real instance at
`Players.LocalPlayer.PlayerScripts.Client.UI.<name>` and writes its answer into
a `StringValue` you read on the next call. That probe shares the game's cache;
the executor does not. Clean both up afterwards.

⚠️ **`BindableFunction` deep-copies tables across the boundary**, so anything
you read through `BS_Debug` is a snapshot. Poll through a method, not a field.

---

## 8. Two traps specific to this lane

Both cost a cycle and neither was visible in the code.

**A rotated part as a model's `PrimaryPart` makes `PivotTo` destroy the
rotation.** Several props are built on a cylinder, whose round axis is X, so the
base part carries a 90° roll. `Model:PivotTo(spot)` sets the PrimaryPart's
CFrame to `spot` outright and throws the roll away — it was laying the fern's
pot on its side. Every prop now gets an explicit invisible `Root` at the
model's own origin (`finish(m)`), so one `PivotTo` puts the base on the surface
upright, with no per-prop offsets to maintain.

**`TraderStation_*` has no `PrimaryPart`, so its pivot is bounding-box derived
— and parenting anything into it moves that pivot.** First prop landed right;
every one after was ~1.3 studs off and drifted further on each re-place. With
three props in, station 2 reported its own `DSK_Top` **8 studs** from where the
three clean stations agreed. And it is not only this lane's problem:
`Interactables` (DESK_FLIP) and `SetPieces` read those same pivots, so props
left inside would quietly move the ground under two other systems. Hence both
halves of the fix — frame off the anchored **`DSK_Top`**, and park props in
`Workspace.BS_DeskProps` so the station model is never touched.

---

## 9. The one thing to remember

Andrew can tell the difference between work done to finish fast and work
done to make the game good, and she has said so directly. When something looks
suspicious, **measure it** — this lane alone found a shop with no client, six
items selling nothing, 141 labels sitting exactly on the legibility floor, a
texture layer eating 41% of a page's instances, and two placement bugs that
were invisible to reading.

And when you are choosing what to build: **pick the funnier one.**
