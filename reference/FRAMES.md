# BrokeStreet — Reference Frame Index

Source: screenshots of a short-form video of an existing trading-office game.
These are the **visual target** for BrokeStreet (Roblox). Files live in `reference/frames/`.

> **Also see `reference/competitors/RSE2.md`** — a screenshot of *Roblox Stock
> Exchange 2*, added 2026-09-27. It is NOT one of these video frames and does
> not set BrokeStreet's art direction; it is a bar for how dense and polished a
> Roblox trading terminal can be, and it lists concrete gaps in ours.

---

## ⚠️ GLOBAL READING RULE — READ BEFORE USING ANY FRAME

Every frame is a still from a captioned short-form video. Each one has **burned-in
auto-caption subtitle text** floating in the middle of the image (words like
"it's", "down", "random", "always", "information", "market", "your", "play as",
"share", "account"). There is also a **▶ play-button overlay** dead center in most frames.

**Both are artifacts of the video player and the captioner. They are NOT part of the
game. Never model them, never reproduce them, never treat them as UI.**

Read *past* the caption and the play button — the useful content is the environment
behind them: walls, ceiling, props, lighting, and the in-world screens.

### Exceptions — frames where on-screen text IS real game UI
These three frames contain **actual in-game UI that must be replicated**. In these,
everything except the floating caption word and the ▶ button is real:

| Frame | What is authoritative |
|---|---|
| `05_TRADING_GUI_MASTER.png` | The **entire trading terminal GUI**. This is the master spec for the trading screen. |
| `07_PHONE_FEED_GUI.png` | The **entire in-game phone social feed UI**. |
| `08_TV_NEWS_BROADCAST.png` | The **TV news broadcast frame**: lower-third LIVE banner + headline crawl. |

`04_ticker_header_event.png` is a partial exception: the **ticker strip at the top is
real UI** and should be replicated; the rest of that frame's content is a scripted
event and is explicitly NOT to be copied (see below).

---

## Frame-by-frame

### 01_thumbnail_office_basketball.png
Video thumbnail composited over gameplay. **Ignore the thumbnail card** (the cartoon
office + "BROKE STREET" yellow title block) — that's marketing art, not the game.

**Useful content = the background behind the card:**
- Grey-blue office wall, lighter grey floor, clean flat-shaded low-poly style.
- **Wall-mounted basketball hoop**: white backboard with red border and red inner
  square, orange rim, white net. Mounted high on the wall. Interactable prop.
- **4 framed certificates/diplomas** on the left wall in a 2×2 grid — thin dark
  frames, off-white mats, tiny illegible text, one has a gold seal/medal.
- Bottom-right: scattered white paper sheets on the floor + what looks like a
  discarded prop. Office is meant to look lived-in / slightly trashed.

### 02_jail_gameover.png
**Jail / bust state.** Ignore the red caption word.
- First-person or third-person view of a character behind **thick vertical dark-grey
  bars**, dark cell background.
- Character wears a **navy suit, white shirt, blue tie**, gold watch on the wrist.
- He holds a **mugshot placard**: white board, black text reading `NYPD` and an
  arrest number (`00429…`).
- This is the **fail/arrest end state** — the consequence screen for getting caught
  (insider trading / cheating). Confirms a crime-and-punishment loop exists.

### 03_elevator_cop_arrest.png
**Elevator + police arrest mechanic.** Ignore the caption word "random".
- Main office interior, wide shot. Grey-blue walls, grey floor, white drop ceiling
  with recessed rectangular **flood/panel lights**.
- **Elevator in the back wall**: metal double doors, dark surround, and an **LED floor
  indicator above the doors reading `12`** with up/down arrows. This is the corner
  elevator.
- A **police NPC** (blue uniform, peaked cap, holding something at the ready) stands
  directly in front of the open elevator — cops **arrive via the elevator**.
- Foreground character: **black suit, black tie, gold watch**, and **handcuffs /
  restraint visible on the wrist**. Being arrested.
- A **large gold/yellow sack or money bag** sits on the floor behind him.
- Note the wall colour split: darker blue-grey band near the ceiling, lighter grey
  below. Good reference for wall material setup.

### 04_ticker_header_event.png
⚠️ **Do NOT copy the event depicted here.** The scene shows a plane flying at an
office tower — a 9/11 reference. This is off-limits and will not be reproduced.

**The only reason this frame is kept is the UI at the top:**
- **Ticker / header strip**: a black horizontal bar, LED dot-matrix styling.
  Shows `BTC` followed by a **green upward triangle ▲** and a percentage (`0%`).
  Green = up. Implies red + downward triangle for down.
- Also visible: a first-person **hand holding a lit cigar**, gold watch, and
  **stacks of cash** on the desk in front of the camera. Confirms first-person
  arms + prop holding.
- Background: cartoon NYC skyline through floor-to-ceiling windows, blue sky.

### 05_TRADING_GUI_MASTER.png ⭐ AUTHORITATIVE UI SPEC
The **trading terminal**, viewed on the in-world monitor. This is the single most
important reference in the set. Replicate it closely. Layout:

- **Overall**: dark navy/near-black panel, rendered on a beige/cream CRT-style
  monitor bezel. Sharp, flat, high-contrast.
- **Top-left**: small toolbar — a `Free Mode` pill button, a pencil/edit icon, a
  trash/delete icon.
- **Main left area (~65% width)**: **candlestick chart**. Green up candles, red down
  candles, thin wicks. Faint horizontal gridlines. **Right-edge price axis** with
  labels descending `1,020 / 1,016 / 1,012 / 1,008 / 1,004 / 1,000`. **Bottom time
  axis** reading `00:15 / 00:30 / 00:45 / 01:00` — so a round is timed in
  minutes:seconds. A small volume strip sits at the bottom-left of the chart
  (marked with an eye/hide toggle and `vol`).
- **Right rail — asset list**: rows of tradable assets, each with name, price, and a
  % change coloured green (up) / red (down):
  - `BTC   1,015.48   ▲ +1.94%` (gold/yellow label)
  - `GOLD  1,501.23   ▼ -0.11%`
  - `OIL   1,495.04   ▲ +1.01%`
  - `BNN   100.91     ▼ -1.65%` (red)
  - `1,504.51  +0.13%` (fourth/fifth row)
- **Right rail — order entry** (below the asset list):
  - A **stake stepper**: `−` button, `$ 1M` amount display, `+` button.
  - A row of three: green **`BUY`** button, a **`x100`** leverage/multiplier button
    (centre), red **`SELL`** button. Leverage is explicit and extreme.
- **Right rail — session panel** (bottom):
  - Header `NY SESSION`
  - `OPEN PROFIT   $0`
  - `LAST TRADE    $0`
- **Bottom-left tab bar**: `OPEN 0` | `CLOSED 1` with a `Close All` action on the right.
- **Positions table headers**: `Asset | Side | Margin | Units | Profit | Fees`.
- **Centre overlay — trade result splash**: radial sunburst rays behind large text:
  `TRADE CLOSED` (yellow/gold, bold, outlined) then
  `+$184.61K` (huge, bright green, bold) then
  `+121%` (green, smaller, below). A coin/token icon floats beside it.
  This splash animates in on close and fades out.

### 06_office_desks_wide.png
**Main office floor layout reference.** Ignore the caption word "information".
- Wide shot of the open-plan office. Grey-blue walls, plain grey floor.
- **White drop ceiling** with **recessed rectangular panel lights** — at least 4
  visible in a regular grid. This is the ceiling treatment to replicate.
- **Desk pods**: light cream/white rectangular desks pushed together in facing pairs,
  each with a **beige CRT-style monitor**, and **teal/cyan office swivel chairs**
  (5-star base, castors). At least 3 chairs visible.
- Left wall: a **grey 3-drawer filing cabinet** (silver handles) and a **potted plant**
  (terracotta pot, green leaves).
- Left wall: a **wall sconce / light fixture** (small white box light).
- A **desk lamp** on one of the desks.
- Far wall: floor-to-ceiling windows with the blue-sky skyline.
- Bottom of frame: first-person hands/arms visible.

### 07_PHONE_FEED_GUI.png ⭐ AUTHORITATIVE UI SPEC
The **in-game phone**, held in first person. Dark phone body with rounded corners,
held by a cartoon hand. Screen contents (replicate):
- **Header bar**: hamburger menu icon (left), centred title **`FEED`**, thin divider.
- **Post 1 — parody politician**:
  - Avatar: blond cartoon head. Name **`Donny J. Tramp`** with a blue ✔ verified badge
    and a small 🇺🇸 flag. Handle `@realDonnyTramp`. A yellow **`NEW!`** tag, top-right.
  - Body text, all-caps bold: **`WE ARE IN WAR!`**
  - Timestamp `1:37 PM Sep 16`
  - Engagement row: 💬 comment icon + `6.45K`, ♥ like icon + `31.4K`,
    ➤ share icon + `1.24K`.
- **Post 2 — meme account**:
  - Avatar: generic circle. Name **`Trading Memes`**, handle `@TradingMemes`.
  - Body: an **embedded image meme** (a tall figure and a short figure, captioned
    "When I trade" / a reply caption) — i.e. posts can carry images.
  - Timestamp `12:54 PM Sep 16`
  - Engagement: 💬 `4.5K`, ♥ `32.4K`, ➤ `6.57K`.
- **Post 3 — influencer**:
  - Avatar: dark photo. Name **`LCT`** with blue ✔, handle `@LCT`.
  - Body: `I'm feeling bearish today`
- **Design language**: near-black background, white primary text, grey secondary
  text, blue verified checkmarks, yellow accent tags, generous row spacing,
  thin separators between posts.
- **Function**: this is the **news / signal feed**. Posts move the market. Reading it
  is how the player gets an edge — it's the information layer of the game loop.

### 08_TV_NEWS_BROADCAST.png ⭐ AUTHORITATIVE UI SPEC
An **in-world wall-mounted TV** playing a news broadcast. Ignore the caption "market".
- TV: black bezel, wall-mounted, displaying the broadcast full-frame.
- **Broadcast content**: a parody politician (blond cartoon figure, dark suit, red tie)
  standing at a **presidential podium** with a gold/blue seal, flanked by **two US
  flags**, in front of a beige wall with a framed portrait. Same character as
  `Donny J. Tramp` in the phone feed.
- **Lower third**: a **red `LIVE` badge** on the left, then a black banner with the
  headline in white caps:
  `TRAMP: YOU'LL BE TIRED OF WINNING…` (a scrolling crawl).
- **Function**: the TV is the second information channel, parallel to the phone.
  Headlines telegraph market moves. Replicate the LIVE badge + crawl layout.

### 09_desk_pc_prompt.png
**The player's own workstation + the interaction prompt pattern.** Ignore "your".
- A **beige/cream CRT monitor** on a plain white desk, showing the trading terminal
  in miniature (red/green candles, a **`Gold`** asset label with a gold coin icon,
  price `$1.47…`, and the buy/sell UI on the right edge).
- **Interaction prompt rendered in world space, on the monitor**:
  yellow/gold bold text **`Your PC`** with, beneath it, **`E Interact`** where `E` is
  in a small key-cap box. This is the ProximityPrompt styling to copy.
- The monitor has a **white outline/highlight glow** when hovered/near — selection
  highlight confirmed.
- Desk props: **beige keyboard**, **white mouse on a mousepad**, a **mesh pen/pencil
  cup**, a **white desk fan** (visible blades, round cage), and a **calculator** at
  the left edge.
- Window behind: skyline, blue sky.

### 10_flex_moneygun_chair.png
**Flex / cosmetic / emote layer.** Ignore "play as".
- A character sits in a **teal office swivel chair**, mid-spin.
- Outfit: **grey suit**, white shirt, black tie, **black sunglasses**, gold watch.
  Cosmetics/outfits are a thing.
- He holds a **red "FLEX" money gun** (clearly labelled `FLEX` on the side) firing
  **green dollar bills** that arc through the air and litter the floor.
- Background wall: a **red-framed poster/whiteboard**, a **round wall clock**,
  a **notice board with sticky notes** (yellow/green squares), a door.
- Floor: a small blue item (drink/can?) and scattered bills.
- **Function**: pure flex/status expression. Strong monetization hook (gamepass).

### 11_vending_machine_emotes.png
**Vending machine + social/emote interaction.** Ignore "share".
- Main office, first-person view with **both hands visible in frame making rude
  gestures** at another player — emotes are player-to-player and expressive.
- **Vending machine** against the wall: tall dark-grey body, glass front with
  **visible product rows** (red, orange, yellow items), a **red circular button/coin
  return** low on the right, and a side control panel. Interactable — buys consumables.
- Two NPCs/players present: the **blond politician character** on the left (gold watch,
  navy suit) and a **black-suited character** on the right, also gesturing.
- Right wall: a **green/teal locker or utility cabinet** with a **pink/orange flyer or
  poster taped to it** and what looks like a small sign.
- A **newspaper on the floor**; a small green object on the floor.
- Same white ceiling + recessed panel lights.

### 12_cash_counter_room.png
**The cash-out / bank side room.** Ignore "account".
- A **small plain side room**: white/light grey walls, no windows, a single
  ceiling light panel. Deliberately bare compared to the main floor.
- A **plain white table** across the room.
- On the table: a **cash counting machine** — boxy, off-white/grey body, a **keypad
  and small display on the right**, and a **stack/fan of green banknotes** feeding
  through the top. This is the prop that likely needs to be **modelled in Blender**
  (or generated) — nothing stock will match.
- An **NPC teller/broker** behind the table: **grey suit, black sunglasses**, smoking
  a **cigar** (lit, glowing tip).
- Foreground: first-person hand with a **lit cigar**, gold watch.
- **Function**: this is where you convert / deposit / withdraw — the banking room,
  reached through the door seen from the main floor.

---

## Consolidated art direction (derived from all frames)

- **Style**: flat-shaded, low-poly, cartoon-realistic. Almost no texture detail.
  Soft ambient lighting, minimal shadows, high readability.
- **Palette**:
  - Walls: blue-grey (`~#6E7B8C`) upper band, lighter grey (`~#8A929B`) lower
  - Floor: flat mid-grey (`~#7E858C`)
  - Ceiling: white/off-white panels with recessed rectangular lights
  - Desks/monitors/keyboards: cream / beige (`~#E8E2D5`)
  - Chairs: teal / cyan (`~#3FA8B8`)
  - Accents: green (gains, `~#2ECC40`), red (losses, `~#E74C3C`),
    gold/yellow (money, prompts, `~#F5B301`)
- **Sky/windows**: cartoon NYC skyline, pale blue sky, no clouds detail.
- **Characters**: suits (navy / black / grey), ties, gold watches, sunglasses.
  Chunky cartoon proportions.
- **Prompt styling**: gold bold label + `E Interact` keycap beneath, white outline
  highlight on the target part.

---

## Later additions

### 14_DESK_DETAIL_MASTER.png ⭐ AUTHORITATIVE PROP SPEC
The single best reference for **desk prop detail**. Ignore the caption word and ▶ button.
A trader workstation shot close, against the window/skyline. Visible on the desk:

- **Beige CRT monitor** running the live terminal — red/green candles, a yellow-labelled
  asset row down the right side, buy/sell controls. The screen is clearly a *live UI*,
  not a static picture.
- **Beige keyboard**, chunky retro, full key grid, slight wedge profile.
- **White mouse** on a plain pad, right of the keyboard.
- **Desk fan**: white/pale body, **round wire cage with the blades clearly visible
  through it**, tilt head, weighted base. The cage reads as spokes, not a transparent shell.
- **Mesh pen cup** (dark wire basket) holding pens.
- **A corded desk phone / headset** at the left of the desk — dark, with a coiled cord.
- **A second calculator** at the right edge, pale with a dark keypad grid.
- **Plain white desk** with a thin top and dark slim metal legs.
- **Teal office chair** foreground, padded seat and back.
- Window behind with the cartoon NYC skyline.

### 15_desk_corner_shadyguy_card.png
Close desk corner. Ignore the caption and ▶ button. Useful for two things:

1. **Prop detail**: the desk fan again (cage + blades + base dial), a **yellow hardback
   book**, a **chunky pale calculator with a dark keypad grid**, a dark mousepad, and a
   pale round object (mouse/paperweight).
2. **UI**: a **"SHADY GUY" interaction card** — a dark translucent rounded panel with the
   label in bold gold/cream letter-spaced caps, anchored over the world. This is the
   styling for NPC/shop interaction cards.
3. The floor here is **red carpet**, not grey — so the shop / shady-dealer area is a
   visually distinct space from the grey trading floor.
