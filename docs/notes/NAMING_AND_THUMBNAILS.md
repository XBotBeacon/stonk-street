# Naming and thumbnails

Written 2026-09-27. Andrew raised two things: the name may collide with an
existing title, and she wants thumbnail concepts.

---

## Part 1 — the name

> **DECIDED 2026-09-27: the game is STONK STREET.** The display strings were
> renamed the same day — see "What changed" at the end of this section. The
> reasoning below is kept because it is the argument to re-read if anyone
> proposes changing it again.

### The recommendation: **STONK STREET**

She asked "what would do best for Roblox?" — which is a different question from
"which is funniest", and it is the right question to ask, because on Roblox the
title and the thumbnail *are* the entire pitch. Nobody reads a description.

**Why STONK STREET wins on Roblox specifically:**

1. **It is a search term the audience already types.** "Stonk" is native
   vocabulary to the Roblox demographic in a way that "broke" and "bust" are
   not. People searching for a trading game type *stonk*.
2. **It says the genre in one word.** A player who has never heard of the game
   knows what it is from the title alone. Discovery on Roblox is unforgiving
   about this.
3. **It keeps the wordmark lockup exactly.** `STONK` white, `STREET` gold — the
   two-part split already built in `Menu.luau` and `LoadingScreen` needs no
   redrawing.
4. **It is already in the game.** `STONK` is one of the five tradeable assets
   in `Config.ASSETS`, so the name is a thing you can buy inside the product.
   That is a free bit of coherence.
5. **Collision risk is near zero**, which was the reason for the exercise.

**On BUST STREET** — she is right that it is funnier, and to an adult ear it is
the better joke. Two reasons I would not lead with it: "bust" reads as
*failure* rather than as *trading*, so the title sells the downside before the
player knows there is an upside; and it is ambiguous to a younger player in a
way "stonk" is not. If the joke in the title matters more than search, take it
— it is a good name and the lockup still works.

**A note on the legal worry, and I am not a lawyer.** Titles are not
copyrightable, so the exposure is trademark, not copyright. The practical risk
on Roblox is not a lawsuit — it is that a complaint gets the experience taken
down while it is sorted out, whatever the merits. That is the real reason to
move, and the reason to move now rather than after launch.

### What changed — done 2026-09-27

Only **six display strings** carried the name. All six are renamed:

| File | What |
|---|---|
| `src/client/UI/Menu.luau` | the two-part rich-text wordmark in `_buildTopBar` |
| `src/replicatedfirst/LoadingScreen.client.luau` | the same lockup, the `SECURITIES LLC` eyebrow, and the monogram in the mark (`BS` → `SS`) |
| `src/client/UI/Alerts.luau` | the collapse card's kicker |
| `src/client/WallDisplays.client.luau` | the in-world wall header |
| `src/shared/InteractDefs.luau` | `PAPER_MASTHEAD`, the toilet newspaper |

### What deliberately did NOT change, and must not

**Every internal identifier keeps the `BrokeStreet` prefix.** There are sixteen
of them — `BrokeStreet_Map`, `BrokeStreetHUD`, `BrokeStreetMenu`,
`BrokeStreet_Jail`, `BrokeStreet_Interact` and so on. They are instance names
and action names, never shown to a player, and two categories of them are
actively dangerous to touch:

- **`BrokeStreet_Map`, `BrokeStreet_Jail`, `BrokeStreet_Interact`** name
  geometry that lives in the **place file**, not in `src/`. Renaming the code
  reference without renaming the instance in Studio breaks every lookup.
- **`BrokeStreetProfiles_v1`, `BrokeStreetLifetime`, `BrokeStreetLobbies_v1`**
  are DataStore and MemoryStore keys. Renaming one does not migrate the data,
  it **orphans it** — every saved profile, every lifetime cash total and every
  leaderboard entry would silently read as empty.

If the prefix ever does get cleaned up, the datastore names need a real
migration and are worth leaving alone regardless. There is no player-visible
benefit to renaming any of them.

### Still to do by hand

- The **published place name** on the Creator Dashboard (and the second place,
  when it exists — see `docs/notes/PUBLISH_SECOND_PLACE.md`).
- Prose in `DESIGN.md`, `docs/notes/ISSUES.md` and the other docs still says Broke Street.
  Harmless, and safe to leave until something else brings you into each file.

### One small collision to be aware of

`STONK` is also one of the five tradeable assets (`Config.ASSETS`), displayed
as "Stonk Ind." So the game is named after a street, and one of the companies
on it shares the name. That reads as deliberate rather than as a mistake — but
if it ever feels confusing on the ticker, the asset is the thing to rename, not
the game.

---

## Part 2 — thumbnail concepts

### The constraints that actually matter

Roblox serves thumbnails at **1920×1080**, and players see them at roughly
**256px wide** on a phone. Everything below is designed around that:

- **One focal point.** Not a scene — a subject.
- **Text: three words maximum**, and it must survive being 40px tall.
- **A face, or a thing with a face.** Roblox CTR data is brutally consistent on
  this. The bull statue counts.
- **High contrast, dark background.** Navy and gold is already a strong
  combination against the mostly-bright Roblox grid.
- **No UI screenshots.** A picture of a chart converts badly. The game is about
  the *feeling*, and the feeling is greed and panic.

Frame `01_thumbnail_office_basketball.png` in `reference/frames` is the existing
reference for this and is worth rereading before shooting any of these.

### The concepts

**1. THE ELEVATOR — recommended**
The single best asset the game has. A cop stepping out of the open elevator,
lit from behind so he reads as a silhouette with a gold rim. Foreground, out of
focus, a trader's head turning. Text: **"THE ELEVATOR DINGED"** or just
**"HE'S HERE FOR YOU"**.
*Why it works:* it is a threat, not a feature list. It says nothing about
trading and everything about consequence, and consequence is what makes people
click. Uses `COP_Officer` and `ELV_Frame`, both built.

**2. THE MONEY GUN**
A trader mid-air over a desk, money gun firing, cash filling the frame. Broad
grin. Text: **"ONE BANK ACCOUNT"** with a small **"FOUR TRADERS"** beneath.
*Why it works:* it is the joy half, and it is the most recognisably Roblox
image of the set. Uses `FLEX Money Gun`, built.

**3. TWO FACES, ONE NUMBER**
Split composition. Left: a trader elated. Right: a trader with their head in
their hands. Between them, a single gold number going red. Text: **"ONE BANK
ACCOUNT"**.
*Why it works:* it communicates the co-op hook — that someone else can sink you
— in one image, with no text explaining it. This is the concept most likely to
explain the actual game.

**4. THE BULL**
Tight on the bull statue, gold, lit hard against navy, one trader's hand
reaching to rub its head. Text: **"RUB IT FOR LUCK"**.
*Why it works:* clean, iconic, the easiest to read at 256px, and it doubles as
a logo direction. Weakest at explaining the game; strongest as a brand image.

**5. THE CELL**
A trader behind the jail bars, still in their suit, holding the bars. Outside
and out of focus, the office carries on without them. Text: **"DAY 3"**.
*Why it works:* deadpan, matches §8 exactly, and it is the most distinctive
image in the set — no other trading game on the platform has a jail.

**6. THE QUOTA BOARD**
Low angle looking up at the wall board, one enormous red number, a small figure
beneath it. Text: **"IT GOES UP EVERY DAY"**.
*Why it works:* dread without a face. Probably the weakest for CTR, but the
best at setting expectations, so it is a good B-test against 1 or 2.

### How to test them

Roblox lets you run several thumbnails on one experience and rotates them.
Ship **1 (elevator)** and **2 (money gun)** together — threat and joy — and let
the platform pick. Add **3** as the third once there is traffic to learn from.

### If you want icons drawn for these

The game icon (the square one, 512×512) is a different job from the thumbnail
and should be the bull's head or the `BS` monogram in gold on navy, with no
text at all — at icon size text is unreadable and just adds noise.
