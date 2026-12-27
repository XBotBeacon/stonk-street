# Handoff — the systems side of BrokeStreet

Written 2026-09-27, at the end of the menu + loading-screen visual pass.

This document exists because the work has split in two. One chat is doing the
**graphical** side — menu, loading screen, HUD, terminal, notifications. This is
the brief for the **systems** side: places, teleporting, the run lifecycle, and
the mechanics that are wired but not finished.

Read `DESIGN.md` for what the game is, `docs/notes/ISSUES.md` for the full live list, and
`docs/DESIGN_SYSTEM.md` before touching anything that draws.

---

## 0. Read this first: there is no version control

`C:\Users\you\OneDrive\Desktop\brokeStreet` **is not a git repository.** On
2026-09-27 two agent sessions edited it simultaneously and only avoided
clobbering each other's work by checking file modification times by hand. There
is no diff, no history and no undo. OneDrive versioning is the only net, and it
is not one you want to rely on mid-session.

**Strong recommendation before any further work:**

```bash
git init && git add -A && git commit -m "Baseline before systems pass"
```

It costs ten seconds and it is the difference between "I broke it" and "I broke
it, let me look at what changed".

If a second chat is going to run at the same time as this one, agree the file
boundaries up front — see §6.

---

## 1. The headline item: the GAME place does not exist yet

**All of the teleport code is already written and none of it can run.**

This is the thing to fix first, and it is almost entirely a dashboard task
rather than a coding one.

`Config.PLACES.GAME` is `0`, which the code reads as *"the second place has not
been published."* In that state `Party` deliberately does not teleport — it
starts the run in the current server so the game stays playable as a single
place. That fallback is why everything appears to work today.

What already exists, verified by reading it:

| Thing | Where |
|---|---|
| Reserve a server for a party | `src/server/Services/Party.luau:849` |
| Reserve a server for a solo run | `src/server/Services/Party.luau:902` |
| The actual teleport | `Party:_teleport`, `Party.luau:924` — `TeleportAsync` with `ReservedServerAccessCode` |
| Which place am I? | `src/shared/PlaceRole.luau`, from `game.PlaceId` |
| Studio override | `Config.STUDIO_ROLE` — Studio can never teleport |
| The manual step, written out | `docs/notes/PUBLISH_SECOND_PLACE.md` |

So the intended architecture — **MENU is the hub everyone lands in, runs happen
on reserved private servers** — is exactly what is coded. It is switched off by
one zero in Config.

### What to do

Follow `docs/notes/PUBLISH_SECOND_PLACE.md`. The two steps most likely to be got
wrong, both of which fail quietly:

1. **The new place must be created inside the existing experience**, not as a
   new experience. Teleports between separate experiences are blocked, and the
   failure looks like a teleport that simply does nothing.
2. **Turn on "Enable Studio Access to API Services"** in the experience's
   Security settings. Matchmaking uses MemoryStore and saving uses DataStores;
   without it both silently fall back to in-memory stubs, lobbies do not cross
   servers and nothing persists. The menu already detects this and prints
   `LOBBIES ARE LOCAL` / the data-store warning in Settings, so check those two
   strings are gone afterwards.

### How to know it worked

From `docs/notes/PUBLISH_SECOND_PLACE.md`, and worth running in full:

1. Join the menu place — you should be locked in the GUI and unable to walk.
2. **Create Private** → a 6-character code appears.
3. Second client, **Join by Code** → the member list updates in both.
4. **START** → both clients land in the *same* server and can walk.
5. **Quick Match** from a fresh client finds the listed public lobby.

If step 4 puts the two clients in different servers, the reservation is not
being shared — check both places are in the same experience.

---

## 2. SOLO needs a setup step

Today the SOLO nav item fires immediately: `MenuController:377` sends
`{ action = "solo", difficulty = menu:pendingDifficulty() }` the instant it is
clicked, from anywhere in the menu. `pendingDifficulty()` is whatever the PLAY
screen's picker happens to hold, which on a fresh session is the default
(Broker) — so in practice a solo run is launched with a difficulty the player
never chose.

Andrew's ask: **SOLO should go through the same configuration a lobby does**
— difficulty at minimum — and then drop straight into the run with no
waiting-for-players step.

The server side already does the right thing (`Party.luau:902` reserves a solo
server and teleports a party of one). This is a front-end change plus a
confirmation: a SOLO screen reusing `difficultyPicker` from `UI/Menu.luau`, then
launch. **The UI half belongs to the graphics chat** — coordinate, do not both
edit `Menu.luau`.

---

## 3. The HUD quota bar shows the wrong thing

`src/client/UI/HUDPanel.luau:199`, `self.phaseFill`.

The progress fill sitting directly under the quota label is **phase progress**,
i.e. the clock — and there is already a clock two labels to its left. It spends
the most glanceable strip on the overlay repeating information.

It should show **how close the party is to the quota.** Bank and quota are both
already on the panel, so this is a rewire rather than new data or a new remote.

Worth thinking about while you are in there: what it does when the party goes
*past* quota (overflow is real — `Config.CASH_OVERFLOW_RATE` pays out on it),
and what it does when the Bank goes negative.

---

## 4. Wired but unfinished — the honest list

These all appear to work and do not. Full detail in `docs/notes/ISSUES.md`; this is the
systems subset, roughly in order of how much a player would notice.

| Severity | Thing | Where |
|---|---|---|
| 🔴 | Chairs collapse flat and cannot be driven — both the AlignOrientation and the ride controls are broken | `src/server/ChairService.server.luau` |
| 🔴 | The desk phone is built as "slam the phone"; it is supposed to be an **incoming-call channel** with a choice card | `Services/Interactables.luau`, `PHN_DeskPhone` |
| 🟠 | Sound settings exist and **nothing reads them** — `music` and `sfx` are saved to the profile and no audio system consumes them | `Services/Save.luau`, `Config.SOUNDS` |
| 🟠 | Four of the seven sounds in `DESIGN_SYSTEM.md` §6 do not exist at all | — |
| 🟡 | Cosmetics can be bought, owned and synced, but nothing puts them on the character. `Interactables:setOwnershipCheck` is deliberately unwired, so everyone currently owns everything — wire it at the same time as real gamepasses or the money gun stops being free | `Services/Save.luau`, `Config.COSMETICS` |
| 🟡 | The "clean" shop items (`EXTRA_SLOT`, `INDICATORS`, `SECOND_MONITOR`, `BIG_STEPS`, `FAST_EXEC`, `COFFEE`) are purchasable and owned, and nothing consumes the inventory. Trade and Terminal both need to read `Shop:has(...)` | `Services/Shop.luau` |
| ⚪ | `Heat:bail(payerName)` works and is priced, but no UI calls it. Main already accepts `{ action = "bail" }` on the trade remote | `Services/Heat.luau` |
| 🟡 | Vending machine has a prompt and does nothing | `VM_VendingMachine` |

---

## 5. One bug that is systems, not graphics, despite looking graphical

**The in-game HUD keeps rendering underneath the menu.** `hudGui` is created
once at DisplayOrder 5 (`HUD.client.luau:52`) and nothing ever disables it;
`enterMenu()` (`MenuController:284`) sets a flag and shows the menu but never
touches the HUD. So the menu paints on top while a live HUD — bank, heat, day
clock — shows through it, and ProximityPrompts (`RUB THE BULL`) ignore
DisplayOrder entirely and draw over everything.

The result is two UIs on screen at once showing contradictory numbers, and it
is the main reason the menu reads as broken rather than as a menu.

Fix: `enterMenu`/`exitMenu` toggle `hudGui.Enabled` and the overlay GUI, and
disable prompts the way the terminal already does. That lives in
`MenuController` and `HUD.client.luau`, both systems-side files. **This one is
worth doing early** — the graphics chat cannot fix the menu's appearance around
it.

---

## 6. File boundaries, so two chats do not collide

Agreed split as of this handoff:

| Systems chat owns | Graphics chat owns |
|---|---|
| `src/server/**` | `src/client/UI/Menu.luau` |
| `src/shared/Config.luau`, `MarketModel.luau`, `PlaceRole.luau` | `src/replicatedfirst/LoadingScreen.client.luau` |
| `src/client/MenuController.client.luau` | `src/client/UI/Theme.luau` |
| `src/client/HUD.client.luau` (the GUI toggle in §5) | `src/client/UI/Alerts.luau`, `HUDPanel.luau`, `Terminal.luau`, `Phone.luau` |

`docs/notes/ISSUES.md` and `DESIGN.md` are shared — **append, do not rewrite**, and re-read
immediately before editing. `Config.luau` is shared in practice: the graphics
side needs an `image` field on `COSMETICS`. Say so rather than adding it
silently.

Before editing a shared file, check nobody else is in it:

```bash
find src docs *.md -type f -mmin -20 -printf "%TH:%TM %p\n" | sort
```

---

## 7. Things that are decided, so you do not re-litigate them

- **Fonts.** Luckiest Guy for big moments only (wordmark, `DAY 3`,
  `TRADE CLOSED`, the lobby code). Oswald for every label and button.
  RobotoMono for every changing number. All three ship with Roblox.
- **Colour.** Navy ground, white as the default text colour, gold as structure
  rather than ornament. Green is up, red is down, and neither is ever
  decorative. `Theme.C` is the source.
- **Type is sized, not scaled.** `Menu.luau` and `LoadingScreen` use explicit
  `TextSize` against a logical canvas. `Theme` still uses `TextScaled` with
  `UITextSizeConstraint` caps for the screens that have not moved over.
  **These two approaches need to converge** and `DESIGN_SYSTEM.md` §3 still
  documents the old rule — see the note at the end of `docs/notes/ISSUES.md`.
- **The name may change.** Andrew is concerned "Broke Street" collides with
  an existing title. If it changes, the wordmark is a two-part lockup in
  `Menu.luau` and `LoadingScreen.client.luau`, plus `Config.PLACES` and the
  place name itself.

---

## 8. Suggested order

1. `git init`. (§0)
2. Hide the HUD behind the menu. (§5) — small, and unblocks the graphics chat.
3. Publish the GAME place and fill in `Config.PLACES.GAME`. (§1) — this is the
   one that turns the game from a demo into the thing it is designed to be.
4. Run the five-step verification. (§1)
5. Rewire the quota bar. (§3)
6. Then pick from §4 by severity — chairs and the phone are the two a player
   notices first.
