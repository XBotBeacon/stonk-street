# MONETIZATION SETUP — what to create on the Creator Dashboard

Written 2026-10-02. The code is finished (`src/server/Services/Purchases.luau`,
see docs/notes/ISSUES.md "2026-10-02 — the shop takes Robux"). Nothing can be bought until
the ids below exist and are pasted in. Creating priced products is your call;
nothing has been created.

Experience: **STONK STREET**, GameId / universe `10768166472`, group `OWNER_GROUP_ID`.
Passes and products belong to the experience, so create them once — they work
in both places (menu `75778569375588` and floor `131847111382039`).

---

## 0. The price list (your decision, 2026-10-06) — use these prices

Lots of cheap things, scaling up to the few that matter. Nothing near 400.
This replaces every price further down this file (the tables below have been
updated to match). Code: the `OCT6 PRICES (2026-10-06)` block at the end of
`src/shared/ConfigLate.luau`. Type the same number on the dashboard: once an
item has an id, the shop shows the dashboard's price, not this one.

| what | type | was | **now** |
|---|---|---|---|
| A Snack From The Machine | Developer Product | 25 | **5 R$** |
| Ring The Bell | Developer Product | 49 | **10 R$** |
| A Round For The Floor | Developer Product | 75 | **15 R$** |
| Make It Rain | Developer Product | 99 | **25 R$** |
| The Band | Developer Product | 149 | **39 R$** |
| Three Loadout Slots | Pass | 99 | **25 R$** |
| The Desk Moves | Pass | 99 | **25 R$** |
| The Chant | Pass | 149 | **35 R$** |
| Gold Flex Kit | Pass | 149 | **49 R$** |
| The Signing Bonus (starter pack) | Pass | 149 | **49 R$** |
| The Wardrobe (four suits) | Pass | 199 | **79 R$** |
| The Floor Boss | Pass | 299 | **99 R$** |
| The Executive Package | Pass | 699 | **179 R$** |

Four suits for 79 is about 20 a suit. The Floor Boss is the dearest single
thing in the game at 99.

### The Executive Package, plainly

It is all five passes in one, for less than buying them separately: The
Floor Boss, The Wardrobe, Gold Flex Kit, The Chant and Three Loadout Slots.
(Not The Desk Moves, and not the Signing Bonus.)

- Bought one at a time: 99 + 79 + 49 + 35 + 25 = **287 R$**.
- The Executive Package: **179 R$**. You save 108 (about 38%).
- Its card only shows to players who own at most one of the five. Someone
  who already has The Floor Boss still gets the other four (188 R$ worth)
  for 179, so it is never a bad deal for anyone who can see it. The code
  refuses to start if a future price change breaks that.
- The card's note ("The five are 287 bought one at a time.") is worked out
  from the five prices, so it stays true if you change one.

### Cheap ideas to build (not on sale; nothing below exists yet)

Suggestions only. None of these is in Config, because a thing must work
before it can be sold.

- **Another Snack, Thrown** (5 R$) — the snack, but you throw it at a desk
  and it lands on the keyboard.
- **The Coffee Run** (5 R$) — a paper cup for everyone at your row of desks.
- **Pin It On The Board** (10 R$) — your avatar's photo on the floor's
  "EMPLOYEE OF THE DAY" board until the bell.
- **The Fax** (10 R$) — a fax prints on every desk with one line you pick
  from a fixed list. Nothing typed, so nothing to filter.
- **Ring The Bell, Twice** (15 R$) — the bell, plus the PA reads your name.
- **Desk Plant Upgrade** (15 R$, pass) — the fern gets taller each day you
  survive. Cosmetic.
- **A Second Signing Bonus** (49 R$, pass) — three different Cash items, the
  same deal as the first.
- **The Corner Office Blinds** (25 R$, pass) — Floor Boss owners' blinds open
  and shut on a key. Only if the Floor Boss sells.

## 1. Create these three first

These are the rows the game can actually deliver today.

| # | type | name | price | description to paste | icon idea |
|---|---|---|---|---|---|
| 1 | Pass | The Signing Bonus | 49 R$ | Your first day, dressed. Unlocks three Cash items outright: the Navy Pinstripe suit, the Gold Aviators and The Fern. | The three items on a navy card, gold border, "SIGNING BONUS" in gold caps |
| 2 | Developer Product | A Snack From The Machine | 5 R$ | Six labelled buttons on the vending machine. You get the one you pressed, in your hand. You can eat it. It does nothing. | A crisp packet in the machine's flap, red cabinet |
| 3 | Developer Product | A Round For The Floor | 15 R$ | Everyone on the floor gets a bottle of sparkling cider, and the banner says who bought it. Mechanically nothing. | A cider bottle mid-pop on navy: amber glass, green apple label, gold cap |

Where: Creator Dashboard → STONK STREET → **Monetization → Passes** (row 1)
and **Monetization → Developer Products** (rows 2 and 3). Icons are 512x512.

## 2. Now deliverable: create these five too (updated 2026-10-04)

The Chant was built on 2026-10-03 (lane B). The other four were built on
2026-10-04 (lane L3a; ISSUES "L3a: the four passes deliver") and their
`Config.PURCHASES.DELIVERS` lines are `true`. Paste each description
exactly: it is the text in `Config.ROBUX`, and it says no more than the game
delivers. Three descriptions were edited on 2026-10-04 so they match what
was built (the old text is in the right-hand column; put it back only if the
game is changed to match it).

| # | type | name | price | description to paste | was |
|---|---|---|---|---|---|
| 4 | Pass | The Floor Boss | 99 R$ | The corner desk, gold on everything, and a nameplate you type yourself. | (unchanged) |
| 5 | Pass | The Wardrobe | 79 R$ | Four suits that should not be worn to work. Worn one at a time, like the Cash suits. | "…Stacks with the Cash suits." — the suit slot holds one suit, so "stacks" could be read as a promise of two at once |
| 6 | Pass | Gold Flex Kit | 49 R$ | A gold finish for the money gun, and the notes it fires carry your face. | "A gold money gun, …" — the pass is the finish; the gun is the Cash item |
| 7 | Pass | The Chant | 35 R$ | The chest-thump, the hum, and two more. Everyone on the floor can hear it. | (unchanged) |
| 8 | Pass | Three Loadout Slots | 25 R$ | Three saved outfits, not more. Save what you have on into a slot; WEAR puts it all back on in one press. | OCT6 F5: was "Extra Loadout Slots" / "Save three full loadouts and switch between them in the shop." — she read "extra" as infinite. [HER CALL] the name |

What each one gives, exactly:

- **The Floor Boss** — a desk in the window corner by the hoop (Studio
  geometry, `Furnishings.FBD_CornerDesk`) that only an owner can sit at.
  While an owner sits there everything at it turns gold — desk, chair,
  monitor, phone, lamp, the rug's border, and the owner's own desk props —
  and the wedge on the desk and the plaque on its front carry their
  nameplate. The nameplate is typed in the menu shop (THE NAMEPLATE panel,
  owners only), at most 20 characters, and goes through Roblox's text
  filter every time it is shown. Nobody typed one: the desk says their name.
- **The Wardrobe** — four suits in the menu shop under THE WARDROBE: The
  Smoking Jacket, The Gold Lamé, The Silk Pyjamas, The Velour Tracksuit.
  EQUIP / EQUIPPED like the Cash suits; one suit on at a time. (They are
  colours plus a lapel piece, like the Cash suits, until real Shirt/Pants
  are uploaded: OPEN_ITEMS A11.)
- **Gold Flex Kit** — the money gun turns polished gold with a faint
  glint, and every note it fires has the owner's avatar headshot printed in
  the portrait oval. The gun itself is still the Cash item (today everyone
  holds one, because ownership is not enforced — see §4).
- **The Chant** — four emotes (lane B).
- **Three Loadout Slots** — LOADOUTS in the menu shop: three cards. SAVE
  stores everything you have on in every slot; WEAR puts it all back on;
  SAVE OVER replaces it. Saved with your profile.

Icon ideas are in `docs/notes/ICON_BRIEF.md` (PASS_* rows).

## 3. Where each id goes

`src/shared/Config.luau` is append-only. Add ONE block immediately before the
final `return Config`:

```lua
-- REAL ROBUX IDS (from the Creator Dashboard)
Config.robuxBySku("BUNDLE_SIGNING_BONUS").id = 0000000000  -- pass id
Config.robuxBySku("PROD_SNACK").id           = 0000000000  -- developer product id
Config.robuxBySku("PROD_ROUND").id           = 0000000000  -- developer product id
Config.robuxBySku("PASS_FLOOR_BOSS").id      = 0000000000  -- pass id
Config.robuxBySku("PASS_WARDROBE").id        = 0000000000  -- pass id
Config.robuxBySku("PASS_GOLD_FLEX").id       = 0000000000  -- pass id
Config.robuxBySku("PASS_CHANT").id           = 0000000000  -- pass id
Config.robuxBySku("PASS_LOADOUT").id         = 0000000000  -- pass id
```

**Read §4 before pasting all six pass ids:** the day every pass has a real
id, cosmetic ownership turns on by itself.

That is the whole change. With a real id:

- **The Signing Bonus** — the menu shop card's chip reads BUY · R$, opens the
  Roblox pass prompt, and turns OWNED once bought. The three items appear in
  your cosmetics (and on every later join, so they cannot be lost).
- **Snack / Round** — the menu shows them with ON THE FLOOR on the chip. On the
  floor, every vending machine gets a second prompt, **F — PAY WITH ROBUX**
  (E still gives the free snack). It opens a panel with the six buttons and
  the two cards.

`tools/create_products.py` would create the three rows in §1 through Open
Cloud and print the paste lines. It has not been run; without `--create` it
only prints the plan.

## 4. The ownership switch

`Config.ENFORCE_COSMETIC_OWNERSHIP` stays `false`. Enforcement (the money gun
and champagne stop being in everyone's backpack and need Cash) turns on **by
itself** the day all six passes have real ids. To turn it on earlier, the one
line, in the same block:

```lua
Config.ENFORCE_COSMETIC_OWNERSHIP = true
```

The proposal (§4) recommends the cigar stay free when that happens; that is
not decided here.

## 5. Testing it

Studio purchases are free test purchases. With the ids in, in Studio:

- menu: press the bundle's chip; the prompt says it is a test purchase.
- floor (open the Floor place, or `Config.STUDIO_ROLE = "GAME"`): walk to the
  vending machine, press F.
- dev panel → DATA → "A ROUND FOR THE FLOOR (FREE)" / "A SNACK… (FREE)" runs
  the real delivery with no prompt at all. INFO → "ROBUX STATUS" shows what is
  on sale and how many receipts were granted.
- test suite: `hook:Invoke("tests", "start", "Purchases")`.
- the four passes without ids: dev panel → NEW → THE FOUR PASSES grants each
  one for the session (Studio only, nothing saved), then the shop shows THE
  WARDROBE's suits, LOADOUTS and THE NAMEPLATE; SIT ME AT THE CORNER DESK
  sits you at the Floor Boss's desk. Suite: `"Passes"`.

## 6. M1 (2026-10-05): five more rows, and two changed descriptions

Built and lune-checked; **Studio not run yet** (ISSUES "M1: things people
buy"). Every row is `id = 0` until you create it. Prices are the 2026-10-06
list in §0. Paste each description
exactly: it is the text in `Config.ROBUX` and says no more than the game does.

| # | type | name | price | description to paste | icon idea |
|---|---|---|---|---|---|
| 9 | Developer Product | Ring The Bell | 10 R$ | You ring the brass bell by the lift. Everyone on the floor hears it, and the banner says it was you. | A brass hand bell on a navy plinth, gold rim light, nothing else |
| 10 | Developer Product | Make It Rain | 25 R$ | For 20 seconds notes fall from the ceiling over every desk on the floor, each with your face on it. The banner says who paid. | Banknotes falling on navy, one note in front with a blank gold portrait oval |
| 11 | Developer Product | The Band | 39 R$ | The band (chimpanzees, in shakos) comes out of the lift, marches one lap of the floor and goes back in. The banner says who hired them. | A chimp in a shako with a trumpet, side-on, marching; navy, gold piping |
| 12 | Pass | The Desk Moves | 25 R$ | Four office emotes: the slow clap, the phone to the ear, the desk lean and the finger guns. | Two hands mid slow-clap in white line art on navy, a gold desk edge below |
| 13 | Pass | The Executive Package | 179 R$ | All five passes in one: The Floor Boss, The Wardrobe, Gold Flex Kit, The Chant and Three Loadout Slots. | A gold-cornered navy briefcase, "EXECUTIVE" in gold caps, five small gold tiles on its lid |

**Where:** rows 9-11 under Monetization → Developer Products, 12-13 under
Passes. Icons 512x512.

**The Executive Package price** (updated 2026-10-06, see §0): the five
bought one at a time are 287 R$ (99 + 79 + 49 + 35 + 25), so 179 is a real
38% saving. Its card shows only to players who own at most one of the five
(a pass price cannot vary per player, so anyone owning two would overpay).
The note's total is worked out from the five prices, and the game refuses
to start if the bundle stops being cheaper than any four of the five.

**Description changes on rows you may already have created** (paste the new
text on the dashboard too):

| row | new description / note | why |
|---|---|---|
| Gold Flex Kit (pass) | **desc:** A gold money gun, yours while you own the pass, and the notes it fires carry your face. **note:** If you bought the Cash gun as well, that one turns gold too. | The pass now INCLUDES the money gun (lent while owned), so it delivers what it says to a buyer without the 25,000-Cash gun |
| The Signing Bonus (note only) | About six days of Cash, on day one. | "Cheaper than buying the three" compared Robux to Cash |

### Paste lines (same block as §3)

```lua
Config.robuxBySku("PROD_BELL").id        = 0000000000  -- developer product id
Config.robuxBySku("PROD_RAIN").id        = 0000000000  -- developer product id
Config.robuxBySku("PROD_BAND").id        = 0000000000  -- developer product id
Config.robuxBySku("PASS_DESK_MOVES").id  = 0000000000  -- pass id
Config.robuxBySku("BUNDLE_EXECUTIVE").id = 0000000000  -- pass id
```

(That block goes at the end of `ConfigLate.luau`'s function now — Config.luau
is over Studio's size limit.) The two new passes do **not** count towards the
ownership switch in §4: it still turns on when the original six have ids.

### Regional pricing (quick win Q1) — now safe to turn on

Every card, the vending machine, the desk shop's FOR THE FLOOR section, the
first-purchase card and the bell's prompt read the price from
`MarketplaceService:GetProductInfo` (`shared/RobuxPrice`, cached 10 minutes,
falling back to the Config price), so the number shown is the number the
prompt asks for. Turn regional pricing on per item on the dashboard
(passes and developer products). Do **not** turn it on for a gift product if
gifting is ever built (that needs the User Price Level check first).

### Where each one is sold

- **Ring The Bell** — at the bell stand by the lift (a prompt, F / Y).
- **Make It Rain, The Band, A Round For The Floor** — the vending machine's
  Robux panel (F), and the desk shop's FOR THE FLOOR section between days.
  A Round is also offered as a card at THE LEAVING DO.
- **The Desk Moves, The Executive Package** — the menu shop's GAMEPASSES.
  The order there is now: The Signing Bonus first, then The Floor Boss
  (`Config.ROBUX_SHOP_ORDER`).
- **The first-purchase card** — once per player, ever: in the shop phase after
  their first survived day, if they own nothing, one card offering The
  Signing Bonus. No timer; CLOSE closes it; it never comes back.

### Testing (Studio, purchases are free there anyway)

Dev panel → PLAYTEST → **8 · MONEY**: every product and pass free, the bell
stand, two rains at once (the queue), the four emotes, Gold Flex without a
Cash gun, the first-purchase card. Suite: `hook:Invoke("tests", "start", "Monetization")`.
