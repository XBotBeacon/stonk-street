# STONK STREET — Image Brief (2026-10-07)

Every picture the game still needs, one by one, described closely enough
that you (or an AI image tool) can make it without guessing. Sources:
`docs/notes/ASSETS_NEEDED.md`, `docs/IMAGE_STYLE_GUIDE.md` (descriptions; its
prices are old), `docs/notes/MONETIZATION_SETUP.md` §0 (the prices used here),
`docs/notes/ASSET_SOURCES.md` (what my Roblox dice card game already covers) and
`src/shared/Config.luau` / `ConfigLate.luau` (names and descriptions).

---

## How to use this brief (read first)

1. **Make the picture.** Follow the description under its file name. Make 3–4
   versions and keep the best one. Shrink it to 64 px before you decide: if
   you cannot tell what it is at that size, simplify it.
2. **Name it exactly** as written (capitals, underscores, `.png`), e.g.
   `ICON_CASH.png`, `PASS_FLOOR_BOSS.png`, `BADGE_BULL_RUB.png`.
3. **Save it in `assets/icons/`** inside the brokeStreet folder (one folder for
   all of them is fine; badges and ranks may go in `assets/icons/badges/` and
   `assets/icons/ranks/` if you like it tidy).
4. **Upload it under the Beacon Productions group, NOT your personal account.**
   In Studio, with the STONK STREET place open: View → Asset Manager → Images
   → Import. (Or Creator Dashboard → switch the top-left selector to *Beacon
   Productions* → Development Items → Decals.) Pictures uploaded from
   the owner silently show as blank in a group game.
5. **Paste the IMAGE id, not the decal id.** After upload, right-click the
   image in Asset Manager → *Copy Asset ID*. If you uploaded a Decal on the
   website, drop it into an ImageLabel in Studio once: Studio converts it and
   the ImageLabel's `Image` field shows the real image id. Send that number
   in chat (or paste it into `Config.UI_ICONS` / `Config.ITEM_ART`).
6. **Robux passes, products and badges** also get their picture uploaded as
   their own icon on the Creator Dashboard when you create them (prices
   below). Then send the pass / product / badge id.

### The look, for every picture (the 2026-10-07 taste)

- **Formal, premium, quiet finance.** Think of a private bank's letterhead or
  a watch advert, not a toy shop. Calm, expensive, a little serious.
- **Colours:** navy `#0A1222` / `#101C32` / `#26324A`, warm deep gold
  `#D4AF37` (highlight `#F5CF6A`, shadow `#7A5A12`), off-white `#F2EFE4`,
  pure white for the brightest highlights. Brass `#B48D45` for "cheaper"
  metal. Banknote green `#477351` only on money. Green `#2ECC40` / red
  `#E74C3C` only where the picture is about up or down.
- **Gold is a deep warm metal**, never lemon yellow, never orange.
- **Render style:** clean, softly shaded 3D (or a very clean semi-flat
  render), smooth surfaces, gently bevelled edges, crisp silhouette. One
  object. Soft key light from the top-left, a thin warm-gold rim light on the
  right edge, one small soft shadow underneath (or none for flat UI icons).
- **Not cartoony, not loud:** no thick black outlines, no googly eyes, no
  rainbow, no neon, no sunbursts, no sparkles everywhere, no comic
  "POW" shapes.
- **No text inside any picture.** No letters, numbers, "$" signs, logos,
  price tags with numbers, writing on labels. The game prints names and
  prices itself. (The only exception is the overlay text you add yourself
  to store thumbnails, in an editor.)
- **Transparent background** for every icon, item picture, rank emblem and
  in-game pass picture. Only the game icon and the thumbnails have a full
  background. Badges are a round coin with transparent corners.
- **Never:** dice, casino chips, playing cards, slot machines, roulette,
  spin wheels, lottery balls (no gambling imagery); real brands, car badges,
  watch brands, real banknotes, real people or lookalikes, the Robux logo.
- **Sizes:** 512×512 PNG for everything square unless stated; keep the
  object inside the central ~430 px so nothing important is near the edge.

---

## 1. UI icons

Small, flat-ish, very readable. These are the ones players see most, so
they matter most. All: **512×512 PNG, transparent background**, object
centred and filling about 80% of the width, no shadow or a very faint one.
Style for this group: a clean semi-flat render, two or three tones per
colour, a thin gold edge highlight, no outline. They must read at 20 px.

#### `ICON_CASH.png` — the Cash symbol
- **Where:** next to every Cash price in the shop, the wallet / Cash pill at
  the top of the menu, the Cash buy buttons. On screen about **16–24 px**,
  so this is the most-shrunk picture in the game.
- **Size:** 512×512, transparent.
- **Picture:** a short, neat stack of four or five banknotes seen from a
  3/4 angle above, slightly fanned so the edges show as thin layered lines.
  Notes are muted banknote green `#477351` with a lighter green `#6E9A78` top
  face and a faint fine-line engraving pattern (no numbers, no portrait, no
  "$"). A single **gold paper band** `#D4AF37` wraps the middle of the stack,
  plain and blank. Proportions: about twice as wide as tall, like a real bill
  stack. Soft top-left light, tiny gold glint on the band's edge.
- **Mood:** tidy, bankerly, not a pile of loose cash.
- **Avoid:** "$" symbols, numbers, coins scattered around, flying bills,
  bright cartoon green, sparkles. Note: my Roblox dice card game's cash id
  `129463261909582` belongs to your personal account and will not load here,
  so this one needs a group upload either way (the Spin PNG is fine if you
  re-upload it under the group).

#### `ICON_SHOP.png` — the shop
- **Where:** the SHOP tab and the shop header. About **28–36 px**.
- **Size:** 512×512, transparent.
- **Picture:** a small, elegant shopping basket in the style of the one you
  used in Spin a Kitten, but quieter: a woven basket body in deep navy
  `#101C32` with fine gold `#D4AF37` weave lines, a single curved gold handle
  arching over the top, the rim a polished gold band. Seen straight on with
  a slight 3/4 turn so the inside lip shows as a darker oval. Empty.
- **Mood:** a boutique's basket, not a supermarket trolley.
- **Avoid:** items spilling out, price tags, wheels, a shopping cart, bright
  red/orange.

#### `ICON_CLOSE.png` — the X close button
- **Where:** the X on every panel (shop, career, settings). About **28–32 px**.
- **Size:** 512×512, transparent.
- **Picture:** a round button, deep muted red `#B83A33` (darker at the
  bottom, `#8E2A25`), with a thin gold rim `#D4AF37` and a clean, bold white
  `#FFFFFF` X centred on it, the X's arms with slightly rounded ends, about
  55% of the button's width. A soft highlight across the top third of the
  button like polished enamel. Front view.
- **Mood:** a quality enamel button, not a cartoon "no" sign.
- **Avoid:** bright fire-engine red, a drop shadow that makes it look like a
  sticker, outlines, a square button.

#### `ICON_LOCK.png` — locked
- **Where:** on locked career rewards and items the player cannot have yet.
  About **20–32 px**, often laid over a greyed card.
- **Size:** 512×512, transparent.
- **Picture:** a classic padlock, front view, slightly taller than wide. The
  body is a rounded rectangle of polished gold `#D4AF37` with a soft vertical
  highlight on the left; the shackle is a thick rounded arch of darker gold
  `#B08A2A`, closed. A small navy `#101C32` keyhole in the body's centre.
- **Mood:** a jewellery-box lock: solid, quiet, valuable.
- **Avoid:** hearts, chains, a key beside it, grey steel as the main colour,
  "locked" text.

#### `ICON_LEADERBOARD.png` — the trophy
- **Where:** the LEADERBOARD tab. About **28–36 px**.
- **Size:** 512×512, transparent.
- **Picture:** a two-handled trophy cup in polished gold `#D4AF37`, a
  rounded bowl, two elegant loop handles, a short stem, standing on a
  squared navy `#101C32` plinth with a thin gold line around its top edge.
  Front view, very slight angle. The front of the bowl and the plinth are
  blank.
- **Mood:** a member's club trophy, restrained.
- **Avoid:** a "1", stars, confetti, laurel, a figurine on top, engraving.

#### `ICON_PLAY.png` — PLAY / START RUN
- **Where:** the big PLAY / START RUN button. About **32–48 px** inside the
  button.
- **Size:** 512×512, transparent.
- **Picture:** a play triangle with softly rounded corners, pointing right,
  in polished gold `#D4AF37` with a lighter top face `#F5CF6A`, sitting
  centred on (or without) a navy `#101C32` circle with a thin gold ring.
  The triangle is optically centred (nudged slightly right).
- **Mood:** the play button on an expensive remote.
- **Avoid:** an arrow, a video-site look, red.

#### `ICON_SETTINGS.png` — settings
- **Where:** the settings button. About **24–32 px**.
- **Size:** 512×512, transparent.
- **Picture:** a single cog wheel with eight short, rounded teeth, in
  brushed gold `#D4AF37`, a navy `#101C32` hole in the middle, front view,
  very slight bevel so the teeth catch the top-left light.
- **Mood:** watch movement, not factory machinery.
- **Avoid:** two interlocking cogs, a spanner, grey metal, sliders.

#### `ICON_STREAK.png` — the daily streak (flame)
- **Where:** the daily login streak line in the menu. About **20–28 px**.
- **Size:** 512×512, transparent.
- **Picture:** a single elegant flame, teardrop-shaped with one soft curl at
  the top, outer layer warm gold `#E8A93A`, inner layer pale gold `#F5CF6A`,
  a tiny near-white core at the bottom. Smooth, calm, like a candle flame
  drawn by a jeweller. Front view.
- **Mood:** a steady candle, not a wildfire.
- **Avoid:** red-orange cartoon fire, sparks, a number in the flame, a
  match or a lighter.

#### `ICON_QUOTA.png` — the quota (target)
- **Where:** the quota readout / quota line. About **20–28 px**.
- **Size:** 512×512, transparent.
- **Picture:** a round target of three concentric rings: outer ring navy
  `#101C32`, middle ring off-white `#F2EFE4`, centre bullseye gold
  `#D4AF37`, all edged with a thin gold line. Front view, flat with a soft
  dome highlight. Optionally one slim gold dart stuck dead centre at a
  slight angle.
- **Mood:** a precise, calm goal.
- **Avoid:** red-and-white archery colours, arrows flying, numbers on rings.

#### `ICON_HEAT.png` — Heat (siren)
- **Where:** the Heat meter (how close the police are). About **20–28 px**.
- **Size:** 512×512, transparent.
- **Picture:** a single dome-shaped police beacon light on a short navy
  `#101C32` base with a thin gold rim: the dome is translucent deep red
  `#C0392B`, glowing softly from inside, a bright white highlight on its top
  left. Two very short, thin curved light arcs on each side. Front view.
- **Mood:** a warning, quiet but clear.
- **Avoid:** a police car, a badge with writing, blue-and-red flashing
  chaos, handcuffs.

#### `ICON_BANK.png` — the shared bank (vault)
- **Where:** the shared Bank readout. About **20–28 px**.
- **Size:** 512×512, transparent.
- **Picture:** a round bank-vault door, front view: a thick navy `#26324A`
  steel disc with a polished gold `#D4AF37` outer ring, a gold spoked wheel
  handle (four or five spokes) in the centre, and a ring of small gold bolt
  heads around the edge. Closed. A soft highlight on the upper left.
- **Mood:** old Swiss bank, solid and quiet.
- **Avoid:** a treasure chest, a piggy bank, numbers on a dial, money
  spilling out.

#### `ICON_CAREER.png` — the CAREER tab (briefcase)
- **Where:** the CAREER tab. About **28–36 px**.
- **Size:** 512×512, transparent.
- **Picture:** a slim executive briefcase, front 3/4 view, about 1.4 times
  wider than tall: deep navy leather `#101C32` with a subtle grain, gold
  `#D4AF37` corner protectors, two small gold clasps on the top edge, a
  short rounded gold-and-navy handle on top. Closed.
- **Mood:** a partner's briefcase, polished and plain.
- **Avoid:** papers sticking out, money, a logo or initials on the case,
  brown leather.

#### Shop tab icons (`TAB_WEAR.png`, `TAB_DESK.png`, `TAB_STUNTS.png`)
- **Where:** the shop's tab bar (PASSES / WEAR / DESK / STUNTS). About
  **24–32 px**, side by side, so the three must look like one set: same
  angle, same gold-on-navy palette, same weight.
- **Size:** 512×512 each, transparent.

`TAB_WEAR.png` — **a suit jacket on a hanger.** A navy `#101C32` jacket with
crisp peak lapels, a white shirt collar and a narrow gold tie showing at the
neck, hanging on a slim gold `#D4AF37` coat hanger, front view. No body, no
mannequin. Avoid: pinstripes too fine to see, a full person.

`TAB_DESK.png` — **a desk nameplate.** A polished gold `#D4AF37` wedge-shaped
desk nameplate on a navy marble base, front 3/4 view, its face completely
blank and mirror-bright. Avoid: any engraved name, a whole desk, a computer.

`TAB_STUNTS.png` — **a party popper / confetti burst.** A short gold party
popper cone tilted up and to the right, releasing a small, tidy burst of gold
and off-white confetti strips and two or three thin gold streamers. Keep the
burst compact so it reads at 24 px. Avoid: fireworks, rainbow confetti,
explosions, stars.

(`TAB_PASSES` is already done: the gold star ticket. Make the three above
sit next to it comfortably, i.e. similar gold and similar size.)

#### `ICON_ROBUX.png` — optional, skip
Roblox's own white Robux hexagon is already used. Only send one if you
prefer your own, and never redraw the Robux logo itself.

---

## 2. Robux passes and products (13)

Create each on the Creator Dashboard at the price below, upload the picture
as its icon, and send the id.

- **Size:** 512×512 PNG, **transparent background** (the game shows it on
  its navy shop card at about **72–96 px**; the Roblox store page shows it at
  about **150 px**). Roblox crops pass icons into a circle in some places,
  so keep the whole object inside a **central circle about 400 px wide**.
- **Style:** one object (or one tight group), clean soft 3D, 3/4 view from
  slightly above, soft top-left light, a thin warm gold rim light on the
  right, one small soft shadow. Navy, gold, off-white. Quiet and premium:
  this is the "expensive product photo" look.
- **Optional dashboard version:** if transparent looks weak on the store
  page, save a second copy `<name>_store.png` with a plain navy `#0A1222`
  circle behind the object.

### Passes (one-time purchase)

#### `PASS_FLOOR_BOSS.png` — The Floor Boss · **99 R$** · pass
- **What it gives:** the corner desk, gold on everything, and a nameplate
  you type yourself. Visible from across the floor.
- **Picture:** a tall executive desk chair with a high, deeply buttoned
  back in navy leather `#101C32` and polished gold `#D4AF37` arms and base,
  turned 3/4 toward the viewer, behind the corner of a navy desk edged in
  gold. On the desk's corner, a small blank gold wedge nameplate. In front,
  a short gold stanchion with a few centimetres of navy velvet rope, as if
  the desk is roped off. Everything fits inside the circle.
- **Mood:** the corner office, quietly smug.
- **Avoid:** a person in the chair, writing on the nameplate, a whole room,
  a crown.

#### `PASS_WARDROBE.png` — The Wardrobe · **79 R$** · pass
- **What it gives:** four suits that should not be worn to work (the
  Smoking Jacket, the Gold Lamé, the Silk Pyjamas, the Velour Tracksuit),
  worn one at a time like the Cash suits. Not buyable with Cash.
- **Picture:** a short, polished gold clothes rail on two slim legs, front
  view, holding four jackets on gold hangers, evenly spaced, each turned
  slightly: (1) burgundy crushed-velvet smoking jacket `#6E1F2E` with black
  satin shawl lapels, (2) shiny gold lamé jacket, (3) navy silk pyjama shirt
  with crisp white piping, (4) purple velour track top `#5B2C83` with a gold
  zip. The rail is just wide enough for the four.
- **Mood:** a private tailor's rail.
- **Avoid:** mannequins, people, a shop interior, logos on the tracksuit.

#### `PASS_GOLD_FLEX.png` — Gold Flex Kit · **49 R$** · pass
- **What it gives:** a gold money gun, yours while you own the pass, and the
  notes it fires carry your face. If you also bought the Cash gun, that one
  turns gold too.
- **Picture:** a chunky toy "money gun" (the party kind that sprays notes,
  rounded and plastic-looking, clearly a toy), fully gold-plated and glossy,
  seen side-on in 3/4. From the slot on top, a neat fan of four gold-tinted
  banknotes rises in an arc; the front note shows a **blank oval frame**
  where a portrait would go (the player's face fills it in-game).
- **Mood:** luxury silliness, played straight.
- **Avoid:** anything that looks like a real firearm, a face in the oval,
  numbers or "$" on the notes, a hand.

#### `PASS_CHANT.png` — The Chant · **35 R$** · pass
- **What it gives:** emotes: the chest-thump, the hum, and two more.
  Everyone on the floor can hear it.
- **Picture:** a faceless, smooth mannequin-style torso and head in a navy
  `#101C32` suit with a white shirt and gold tie, front view, one fist
  pressed flat against the chest. From the fist, three thin concentric gold
  rings pulse outward like sound waves, fading as they grow.
- **Mood:** solemn, ritual, slightly absurd.
- **Avoid:** facial features, an open mouth, music notes, a real person.

#### `PASS_LOADOUT.png` — Three Loadout Slots · **25 R$** · pass
- **What it gives:** save three full outfits/loadouts and switch between them
  in the shop. Convenience only.
- **Picture:** a short polished gold rail, front view, with exactly **three**
  slim gold coat hangers hanging evenly from it, each with a small blank navy
  tag on a thread. The rail ends in neat gold stops on both sides, with
  clearly no room for a fourth.
- **Mood:** tidy, organised, a valet's rail.
- **Avoid:** clothes on the hangers, numbers on the tags, more than three.

#### `PASS_DESK_MOVES.png` — The Desk Moves · **25 R$** · pass
- **What it gives:** four office emotes: the slow clap, the phone to the ear,
  the desk lean and the finger guns. Everyone on the floor sees them.
- **Picture:** two hands mid slow-clap, palms just about to meet, white
  shirt cuffs with small gold cufflinks showing at the wrists, just above the
  gold-trimmed edge of a navy desk. Front view, hands centred.
- **Mood:** deadpan approval.
- **Avoid:** faces, a full body, extra fingers, finger-gun pose as the main
  image (keep it the clap), rings with writing.

#### `BUNDLE_SIGNING_BONUS.png` — The Signing Bonus · **49 R$** · pass (starter pack)
- **What it gives:** "Your first day, dressed." Three Cash items unlocked
  outright: the Navy Pinstripe suit, the Gold Aviators and the Fern. About
  six days of Cash, on day one.
- **Picture:** a navy `#101C32` presentation gift box, 3/4 view, a wide gold
  satin ribbon and bow, its lid lifted and leaning against the side. Coming
  out of it: the lapel and gold tie of a navy pinstripe jacket folded inside,
  a pair of gold aviator sunglasses resting on the box's rim, and a small
  potted fern (slightly droopy) peeking out of one corner.
- **Mood:** a welcome pack from a firm that tries a bit too hard.
- **Avoid:** a gift tag with writing, confetti, red/green Christmas colours.

#### `BUNDLE_EXECUTIVE.png` — The Executive Package · **179 R$** · pass (bundle)
- **What it gives:** all five passes in one: The Floor Boss, The Wardrobe,
  Gold Flex Kit, The Chant and Three Loadout Slots. 287 R$ bought one at a
  time, so it saves 108 (about 38%). Only shown to players who own at most
  one of the five.
- **Picture:** a slim navy leather executive briefcase `#101C32`, 3/4 view,
  gold corner protectors and gold clasps, lid slightly open with a soft warm
  glow from inside. Resting in a neat row on the closed half: **five** small
  square gold tiles, evenly spaced, each blank, like five premium cards
  waiting to be handed over.
- **Mood:** "the full package", the most expensive-looking icon in the set.
- **Avoid:** the word "executive", money spilling out, logos on the tiles,
  more or fewer than five tiles.

### Developer products (can be bought again and again)

All five are floor-wide or personal moments: cosmetic, nothing changes
in the market.

#### `PROD_SNACK.png` — A Snack From The Machine · **5 R$** · product
- **What it gives:** you pick one of six buttons on the vending machine and
  get that snack; you can hold it and eat it. It does nothing.
- **Picture:** a single crinkly foil crisp packet, navy `#101C32` with a
  gold band across the middle and a blank off-white label panel, slightly
  crumpled, standing upright, front view. One crisp lying beside it.
- **Mood:** an office vending machine treat photographed like caviar.
- **Avoid:** brand names, nutrition labels, the whole vending machine.

#### `PROD_BELL.png` — Ring The Bell · **10 R$** · product
- **What it gives:** you ring the brass bell by the lift; everyone on the
  floor hears it and the banner says it was you. Nothing else happens.
- **Picture:** a polished brass `#B48D45` hand bell / ship's bell hanging
  in a small brass yoke on a short navy post, tilted mid-swing, a short red
  pull-rope hanging from the clapper. Two short thin curved gold lines on
  one side to suggest the ring. 3/4 view.
- **Mood:** the opening bell of a very small exchange.
- **Avoid:** a church tower, a stock exchange logo, a doorbell button.

#### `PROD_ROUND.png` — A Round For The Floor · **15 R$** · product
- **What it gives:** everyone on the floor gets a bottle of sparkling cider,
  and the banner says who bought it.
- **Picture:** four tall flutes raised and clinking together in a tight
  cluster, seen from slightly below, filled with pale golden sparkling cider,
  a few fine bubbles rising, a small bright glint where the rims meet.
- **Mood:** a quiet toast after the bell.
- **Avoid:** hands, people, bottle labels, wine/beer branding.

#### `PROD_RAIN.png` — Make It Rain · **25 R$** · product
- **What it gives:** for 20 seconds notes fall from the ceiling over every
  desk on the floor, each with your face on it; the banner says who paid.
- **Picture:** a gentle shower of banknotes tumbling down from the top of
  the frame, muted green `#477351` with fine engraving lines, at varied
  angles. One note larger at the front, face-on, with a **blank gold oval
  portrait frame** in its centre. The notes thin out toward the bottom.
- **Mood:** a celebration, but still tidy and elegant, not a mess.
- **Avoid:** a face in the oval, real currency designs, numbers, "$".

#### `PROD_BAND.png` — The Band · **39 R$** · product
- **What it gives:** a marching band of chimpanzees in shakos comes out of
  the lift, marches one lap of the floor and goes back in. Trading carries
  on. Nobody knows why.
- **Picture:** a stylised, friendly chimpanzee (smooth, simple, not
  realistic) marching side-on, one knee raised mid-step, wearing a navy
  marching-band jacket with gold frogging and gold epaulettes and a tall
  navy shako hat with a gold plume, playing a small brass trumpet. Perfectly
  serious expression.
- **Mood:** dignified nonsense.
- **Avoid:** a realistic or scary ape, a crowd, writing on a drum, flags.

---

## 3. Badges (13)

Created on Creator Dashboard → your experience → Badges (steps in
`docs/notes/BADGES_SETUP.md`). Upload the picture there, then send the badge id.

- **Size:** 512×512 PNG. Roblox crops badges to a **circle**, so draw a
  round coin/medal that touches the edges, corners transparent. Keep the
  symbol inside the **central ~360 px circle**.
- **Shown:** about **150 px** on the game page's badge list and in the
  player's inventory.
- **Common style for all 13 (one set):** a round coin with a polished gold
  `#D4AF37` rim that has a fine milled edge like a real coin, a thin bright
  inner gold line, and a **deep navy `#101C32` enamel field** inside. On the
  field, one symbol in raised relief, mostly gold and off-white, lit from the
  top-left. Front view, the faintest tilt. Serious and official, like a
  corporate medal for something silly. No words around the rim.

#### `BADGE_WELCOME.png` — First Day of Work
- **Earned by:** joining the game for the first time. ("Joined the firm.
  Nobody checked the references.")
- **Symbol:** a blank white visitor badge in a clear plastic sleeve, hanging
  straight down from a navy lanyard with a small gold clip at the top.

#### `BADGE_FIRST_DAY.png` — Made Quota
- **Earned by:** surviving a trading day by meeting the quota. ("The number
  was met. Just.")
- **Symbol:** a single gold bar of a bar chart rising to touch a thin dashed
  gold target line, clearing it by a hair, with a small neat gold tick above.

#### `BADGE_SEVEN_QUOTAS.png` — A Full Week
- **Earned by:** meeting quota on seven days in total.
- **Symbol:** a small off-white desk-calendar page on a navy stand, marked
  with seven thick gold tally strokes (five bundled and crossed, then two).

#### `BADGE_LIQUIDATED.png` — Margin of Error
- **Earned by:** having a position liquidated. ("The desk kept the stake.")
- **Symbol:** a single red `#E74C3C` price candlestick, tilted, dropping out
  through the bottom of the coin with two short motion lines above it.

#### `BADGE_ARRESTED.png` — Assisting With Enquiries
- **Earned by:** being taken out of the office in handcuffs (Heat maxed).
- **Symbol:** a pair of gold handcuffs hanging off a round brass lift call
  button whose downward arrow glows warm white.

#### `BADGE_LEAVING_DO.png` — The Leaving Do
- **Earned by:** cashing out a run at the last bell. ("Somebody brought a
  cake.")
- **Symbol:** a small rectangular white sheet cake with one lit candle stuck
  slightly off-centre and a loose decorative gold icing squiggle (not words).

#### `BADGE_HUNDRED_X.png` — Times One Hundred
- **Earned by:** closing a x100 leverage trade in profit.
- **Symbol:** a chunky gold control lever pushed all the way to the top of
  its navy slot, where the very top of the slot glows red. No markings.

#### `BADGE_GG_EZ.png` — Somebody Said It
- **Earned by:** saying "GG EZ" in chat on the floor.
- **Symbol:** an empty white speech bubble with a small gold crown sitting
  tilted on its top corner. The bubble stays empty.

#### `BADGE_MET_VERA.png` — It's Me
- **Earned by:** meeting Vera, the office assistant, properly.
- **Symbol:** Vera's round face in her real colours: bright yellow
  `#FFD60A` disc, pink `#F8826B` blush cheeks, navy `#0A1222` dot eyes and
  smile. One eye very slightly too big and too low, the smile a little too
  wide. Friendly-uncanny, never scary. (The one badge that is not gold.)

#### `BADGE_BOSS_DEFEATED.png` — Margin Call Defeated
- **Earned by:** beating a margin call (the boss fight). ("It will be
  back.")
- **Symbol:** a horizontal health bar with a gold frame, empty except a thin
  last sliver of red at the left end, a clean crack running through the
  middle of the frame.

#### `BADGE_BULL_RUB.png` — For Luck
- **Earned by:** rubbing the bull statue on the floor.
- **Symbol:** the head of a dark bronze `#76522B` bull statue, front view,
  horns forward, its nose rubbed bright shining gold while everything else
  stays dark bronze. (An original bull, not a copy of a famous statue.)

#### `BADGE_STREAK_7.png` — Seven Mornings
- **Earned by:** coming in seven days in a row (daily login streak).
- **Symbol:** an off-white paper punch card standing upright with seven neat
  round holes punched in a row, each hole rimmed with a glint of gold.

#### `BADGE_RANK_VP.png` — Vice President
- **Earned by:** reaching the Vice President career rank. ("There are four
  hundred of them.")
- **Symbol:** one polished brass door plate, blank, sharp at the front, and
  behind it a long row of identical blank brass door plates receding into
  the distance.

**Avoid on every badge:** letters, numbers, "x100", "GG", stars around the
rim, laurels (those belong to the top rank emblem), skulls, blood.

---

## 4. Career rank emblems (7)

- **Where:** the CAREER card in the menu, the staff ID badge, the reward
  strip, and engraved under the player's name on a worn nameplate. Small:
  **24–48 px** on screen, so the difference between ranks must show through
  **metal and number of pips**, not detail.
- **Size:** make at 512×512, export `RANK_<id>.png` at **256×256**,
  **transparent** background. The medallion fills the image; the central
  symbol sits in its middle 60%.
- **The family:** a round medallion, front view, an emblem symbol in raised
  relief in the centre, and a row of small round **gold pips** in an arc
  along the bottom edge: **1 pip for Intern up to 7 for Partner**. Rank by
  rank, the medallion climbs from paper to steel to brass to gold to gold
  with a laurel wreath, the field turns from plain to rich enamel, and the
  rim gets thicker and more finely engraved. Lay all seven in a row when you
  finish: they should look like one escalating set.

| File | Rank | Unlocks at | Medallion |
|---|---|---|---|
| `RANK_INTERN.png` | Intern | start (0 days) | **Thick off-white card**, a plain thin paper edge, no metal at all, a little dog-eared. Centre: a paper coffee cup with a lid, embossed (raised in the card itself). **1 gold pip.** Feels humble and disposable. |
| `RANK_ANALYST.png` | Analyst | 3 days survived + 10,000 lifetime Cash | **Brushed steel rim** (thin, matte), plain **navy enamel** field. Centre: a small desk calculator in steel relief (blank keys). **2 gold pips.** First real metal, still modest. |
| `RANK_ASSOCIATE.png` | Associate | 10 days + 50,000 Cash | **Brass rim** `#B48D45`, a touch thicker, navy enamel field. Centre: a necktie in brass relief. **3 gold pips.** Warmer, starting to feel like a medal. |
| `RANK_VP.png` | Vice President | 25 days + 150,000 Cash | **Polished brass rim** with one fine engraved line inside it, deep navy enamel. Centre: a small blank door plate in brass relief. **4 gold pips.** Clearly a step up in shine. |
| `RANK_DIRECTOR.png` | Director | 50 days + 400,000 Cash | **Gold rim** `#D4AF37`, polished, navy enamel with a faint radial guilloché pattern. Centre: a fountain pen in gold relief, nib down at a slight angle. **5 gold pips.** First full gold. |
| `RANK_MD.png` | Managing Director | 100 days + 1,000,000 Cash | **Thick polished gold rim with fine engraved lines** all round, rich deep navy enamel with guilloché. Centre: an ornate old-fashioned key in gold relief. **6 gold pips.** Heavy and expensive. |
| `RANK_PARTNER.png` | Partner | 200 days + 2,500,000 Cash | **Solid polished gold** medallion (no enamel; the field is gold too, slightly darker and brushed), **framed by a gold laurel wreath** around the outside. Centre: a charging bull's head in high gold relief, horns forward. **7 gold pips.** The only one with a laurel: the top of the ladder. |

**Avoid on every rank:** writing, numbers, roman numerals, stars,
crowns, gems (keep gems out so Partner stays elegant), bright colours other
than navy/gold/off-white/brass/steel.

---

## 5. Game icon and store thumbnails

#### `GAME_ICON.png` — the experience icon
- **Where:** the game's icon on Roblox (search results, home page, friends'
  activity). About **150 px**, and down to about **50 px** in lists.
- **Size:** 512×512 PNG, **opaque**, full bleed (no transparency). Roblox
  rounds the corners, so keep the subject inside the **central ~420 px**.
- **Picture:** the head of a **gold charging bull**, front view, head
  slightly lowered, horns curving forward toward the viewer, polished warm
  gold `#D4AF37` with deep shadows in the folds. Strong warm gold rim light
  all round the silhouette, the nose polished brightest. Background: deep
  navy `#0A1222` with a soft darker vignette and, optionally, a very faint
  navy-on-navy fine engraving pattern (like a banknote's background). The
  head fills about 80% of the frame, centred.
- **Mood:** iconic, confident, expensive. A coin or a bank seal, not a
  cartoon mascot.
- **Avoid:** text or the game name, a full bull body, a copy of a real
  famous bull statue, money, dollar signs, charts, more than one object.

#### Thumbnails `THUMB_*.png` (up to 6)
- **Where:** the game page's image carousel; on a phone each is only about
  **256 px wide**, so one clear subject per image.
- **Size:** **1920×1080 PNG**, full scene. Keep faces and key action inside
  the **central 1600×900**.
- **Important:** Roblox thumbnails must show the real game. Take them as
  screenshots **in the game** (private server, all UI hidden), then grade the
  colour (deeper navy shadows, warmer gold highlights, background a little
  darker and softer). The overlay text, if any, is added by you in an editor:
  max 3 words, white with one gold word, on a navy band in the bottom third.
  Never ask an AI to write the text.
- **Order:** A and B first, then C; D, E, F later.

| File | Scene to stage and capture | Overlay text |
|---|---|---|
| `THUMB_A_ELEVATOR.png` | A police officer stepping out of the open office lift, backlit by bright light from inside so he is a dark silhouette with a gold edge. Low camera, lift centred. Left foreground, big and out of focus: the back of a trader's head in a navy suit, turning to look. | HE'S HERE FOR YOU |
| `THUMB_B_ONE_BANK.png` | Two traders at neighbouring desks, split composition: left one celebrating, both fists up; right one head in hands. Empty space in the middle for a big gold number graphic you add later. | ONE BANK ACCOUNT |
| `THUMB_C_CARRIED_OUT.png` | Side-on: a liquidated trader in a navy suit being dragged by the ankles across the carpet toward the open lift, still clutching a keyboard, while everyone else keeps trading and does not look up. | ONE x100 TRADE |
| `THUMB_D_SNEEZE.png` | A trading desk caught mid-flip in the air, monitors and papers flying, the trader who sneezed frozen with eyes shut, two neighbours recoiling. | BLESS YOU |
| `THUMB_E_MONEY_GUN.png` | A trader in a gold suit and gold aviators standing on a desk, firing the money gun toward the camera, notes filling the frame. | none, or GET RICH |
| `THUMB_F_CELL.png` | A trader in a navy suit behind jail bars, both hands on the bars, flat resigned face; the bright office carrying on out of focus behind. | DAY 3 |

**Avoid in thumbnails:** visible game UI, real logos, anything violent
(no injury, no drawn weapons), dice or gambling imagery.

---

## 6. Optional upgrade: item pictures

**These are optional now.** The game photographs the real 3D models
automatically for the shop and career cards, so every item already has a
picture. Make one only if you want a nicer card than the automatic photo.
If you do: 512×512, transparent, one object, the same premium 3/4 look as
the Robux icons, shown at about **72 px** on the card, named `<ID>.png`.
**Marketplace items need nothing** (Money Spread, Money Stacks, Black Polo,
the Marketplace suits, the arm cast, the police set): Roblox's catalog
picture is used.

**In your hand**
- `MONEY_GUN` — a chunky glossy red toy money gun with a fan of pale green notes.
- `CIGAR` — one long fat cigar with a blank gold band and a soft ember (no person).
- `CHAMPAGNE` — a dark bottle, gold foil, blank label, cork floating above a crown of foam.
- `BIG_CHEQUE` — a huge blank novelty cheque with a tiny normal gold pen leaning on it for scale.
- `BRICK_PHONE` — a 1980s navy brick mobile, blank keys, aerial up.

**The suit**
- `SUIT_NAVY` — navy jacket with gold pinstripes, white shirt, gold tie, on an invisible body.
- `SUIT_CREAM` — cream double-breasted jacket, gold buttons, navy tie, on an invisible body.

**Worn / wrist / neck / nameplate**
- `SHADES` — gold aviators with dark navy mirrored lenses.
- `WATCH` — an absurdly large gold watch with brick-thick links, no numerals.
- `SUSPENDERS` — red braces with gold clips, threaded through a buckled belt (both at once).
- `SLICKBACK` — a floating glossy slicked-back hairpiece with a small gold comb in it.
- `THE_WATCH` — a gold-and-navy diver's watch with a blank paper loan tag tied on.
- `THE_ICE` — DONE (three diamonds). Optional redo: a gold chain with a bull pendant in obviously cheap acrylic stones.
- `NAMEPLATE_GOLD` — a polished blank gold wedge nameplate on navy marble.
- `NAMEPLATE_BRASS` — a dull, slightly tarnished brass nameplate, one screw missing, a bit crooked.

**On your desk**
- `FERN` — a small dying fern in a terracotta pot, lit like a jewel.
- `WATCH_TRAY` — a navy velvet tray with six identical gold watches.
- `TROPHY` — a gold cup on a navy plinth with a blank plate and a blank price sticker still on.
- `GOLD_KEYBOARD` — six oversized blank solid-gold keys on a gold base.
- `DESK_BULL` — a small bronze charging bull, nose and horn tips rubbed gold.
- `SECOND_PHONE` — a navy desk phone with a gold dial, handset jumping, cord unplugged.

**Behind you**
- `OWN_HUMIDOR` — an open dark-wood humidor lined in gold, a row of cigars with blank bands.
- `OWN_ICE_BUCKET` — a gold ice bucket full of ice with a foil-topped bottle neck.
- `AWARD_WALL` — five overlapping gold-framed blank certificates.
- `MODEL_YACHT` — a white model motor yacht with a navy stripe on a gold cradle.

**Beside the desk**
- `SUPERCAR` — a tiny gold toy sports car alone in a far-too-big gold-framed glass case.
- `PUTTING_GREEN` — a comically short putting strip with a gold cup, blank flag and one ball.
- `SAFE` — a navy floor safe, gold dial (no numbers), door ajar, completely empty.

**Once a day (stunts)**
- `CONFETTI_CANNON` — a gold confetti tube firing gold and off-white confetti.
- `ENTOURAGE` — three identical faceless figures in navy suits and sunglasses.
- `LOBSTER_LUNCH` — a red lobster on a plate, gold cloche lifting, an empty tip saucer.
- `PA_ANNOUNCEMENT` — a gold PA horn speaker with three gold sound arcs.
- `SCREENSHOT` — a phone showing one big green up-arrow, a tiny grey fine-print strip at the bottom.
- `JET_SET` — a cream jet seat and oval window revealed as a plywood stage set from behind.
- `RENTAL` — a badge-less black luxury SUV with a big blank rental tag on the mirror.
- `BOXES` — six blank navy-and-cream luxury bags, one tipped over and empty.
- `COURSE` — a ring light and a stack of notes with a blank "prop" sticker band.
- `FOLLOWERS` — a row of identical faceless interns clapping in unison.
- `PARTY` — a mirror disco ball hanging from a single office ceiling tile.
- `THE_EDIT` — three beige monitors with green up-arrows, two gold laser beams crossing.
- `GLOW_UP` — a cheap desk fan blowing a pair of floating gold aviators under a gold spotlight.
- `SNAP` — a hand mid finger-snap, gold cufflink, a tiny storm cloud above.
- `MONEY_BELT` — a ring of banded note stacks standing like a tyre, gold buckle.
- `THE_PUMP` — a gold barbell bent into a sharp peak like a pump-and-dump chart.
- `THE_BURN` — a tidy pile of banded "prop" notes on fire with a red extinguisher beside it.

**Loadouts and group reward**
- `LOADOUT_1` / `LOADOUT_2` / `LOADOUT_3` — an empty gold hanger with one / two / three small gold tags.
- `GROUP_LANYARD` — a navy lanyard, gold clip, a blank white ID card with a gold stripe and three small gold rank bars.

---

## 7. Already done (from my Roblox dice card game, uploaded to the group and wired in)

| Picture | Used as | Image id |
|---|---|---|
| Glossy green check button | `ICON_CHECK` — owned / claimed | 101806551099675 |
| Red gift box with gold trim | `ICON_GIFT` — gifts, the starter pack | 125314868045737 |
| Gold ticket with a star | `TAB_PASSES` — the PASSES tab | 122361487948049 |
| Three blue diamonds | `THE_ICE` item picture | 98889821795715 |

Nothing to do for these. Everything else in sections 1–5 is still needed;
section 6 is optional.
