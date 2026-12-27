# STONK STREET — store page copy (S5, 2026-10-05)

LAUNCH_AUDIT P1-9. CODE drafts it; the owner pastes it into the Creator
Dashboard (Configure > Basic Info) at publish. Nothing here is live. House
style: deadpan, no exclamation marks, PG-13.

---

## 1. The description

Roblox allows 1,000 characters. This one is 874. The first line is the only
line most people read (it is the preview under the title), so it carries the
hook on its own.

```
One bank account. Four traders. Someone is about to press x100.

You work the trading floor at a firm that should not exist. Read the news on the wall TV and the rumours on your phone, then trade live charts from your desk with up to x100 leverage. Have the day's quota in the bank by the closing bell or the firm closes. The quota goes up every day. Get liquidated and you are carried to the lift.

Play solo or with up to three friends on one shared bank: anyone can make the desk rich, and anyone can sink it. The shady tickers pay better and make noise. Make enough noise and the lift goes ding. In between: fire drills, a margin call you fight like a boss, interns let loose, a sneeze that flips a desk, and texts from someone called A.

Spend what you keep on suits, money guns and things that make the whole floor look at you.

Intern is five days. Wolf is fourteen.
```

Check before pasting: the description must not promise anything that is not
in the published build. Every item above is in the game as of 2026-10-05
(MAX_PLAYERS 4, the x100 top of LEVERAGE_LADDER, RUN.DAYS Intern 5 / Wolf 14,
FIRE DRILL, BOSS FIGHT, THE INTERNS, THE SNEEZE, TEXT FROM A, the money gun).
If any one of them is cut, cut its words.

**Social links:** the group only (OWNER_GROUP_ID). Roblox allows group links on the
page; no Discord / YouTube links until those exist and are moderated.

---

## 2. Five alternatives for the first line

1. One bank account. Four traders. Someone is about to press x100. *(used above)*
2. Four traders share one bank account. This has never once gone well.
3. Make the quota by the closing bell. The quota goes up every day.
4. The firm's money, your leverage, and a lift that dings when the police arrive.
5. Buy low, sell high, or get carried out by the ankles. Those are the options.

1 and 2 sell the co-op hook (the audit's brief). 3 sells the loop. 4 and 5
sell the consequence, which is the thumbnail's job too, so they pair best
with thumbnail A.

---

## 3. Genre

- **Genre: Simulation.** Players searching for trading / stock / money games
  browse Simulation; Comedy is the tone, not where they look.
- **Subgenre:** pick from the dashboard's list at publish (Roblox revises it;
  the exact names were not verifiable from here). In order of preference: a
  business / economy / tycoon-type subgenre if offered, else the closest
  "job" or "life" sim. Avoid "Idle" and "Incremental": the game punishes
  idling, and the wrong subgenre brings the wrong players.
- **Max players:** 4 (Config.MAX_PLAYERS).
- **Maturity questionnaire:** answer it honestly for the jokes in the build
  (the poop-stained undies, the arrest). Do
  not guess the rating here; let the questionnaire set it.

---

## 4. Search terms

Roblox has no tag field; search reads the title and the description. The
words people type, most important first, and where each already appears:

| Term | In title / description |
|---|---|
| stonk / stonks | title |
| stock market, stocks | add if a line can carry it naturally (see note) |
| trading, trade, trader | description |
| crypto, bitcoin | not used; only add if a crypto ticker is visible in the thumbnail |
| money, rich, get rich | description ("rich", "money guns") |
| wall street | not used: the title already does the job and "Wolf" covers the tone |
| leverage, x100 | description |
| co-op, friends | description ("friends") |
| simulator, tycoon | genre covers it; do not stuff it into the copy |
| office, job | description ("trading floor") |

Note: if search tests show "stock market" matters, swap the second
paragraph's opening to "You work the trading floor of a stock market firm
that should not exist." Do not stuff a keyword list at the bottom of the
description: Roblox treats it as spam and it reads as spam.

---

## 5. Thumbnail shot list

Rules from NAMING_AND_THUMBNAILS Part 2: 1920 x 1080, read at 256 px wide,
one subject, three words of text at most, a face, navy and gold, no UI
screenshots. The audit asks for concepts 1 (the elevator) and 3 (two faces,
one number) first; the funniest moments from PROMO_AND_SOUNDS fill the rest.
Ship A and B together, add C once there is traffic to compare.

| # | Shot | Staging | Text |
|---|---|---|---|
| **A** | **THE ELEVATOR** (concept 1) | The cop stepping out of the open lift, backlit to a silhouette with a gold rim. A trader's head in the foreground, out of focus, turning. Low camera, lift centred. | HE'S HERE FOR YOU |
| **B** | **TWO FACES, ONE NUMBER** (concept 3) | Two traders at neighbouring desks: left one celebrating, right one head in hands. Between them, the shared bank number large, in gold turning red. The number is a graphic laid on, not a screenshot of the HUD. | ONE BANK ACCOUNT |
| **C** | **CARRIED OUT** (promo clip 1) | A liquidated trader dragged to the lift by the ankles, still holding the keyboard; the rest of the floor not looking up. Side-on, the lift on the right edge. | ONE x100 TRADE |
| D | **THE SNEEZE** (promo clip 8) | The desk mid-flip, monitors and papers in the air, the sneezer frozen mid-sneeze, two traders recoiling. Freeze the frame at the top of the flip. | BLESS YOU |
| E | **THE MONEY GUN** (concept 2) | A trader on a desk firing the money gun at the camera, cash filling the frame, gold suit. The joy shot, to rotate against A. | (none) or GET RICH |
| F | **THE CELL** (concept 5) | A trader in a suit behind the jail bars, hands on the bars; the office going on out of focus behind. | DAY 3 |

Staging notes:

- Stage it in a private server, never a live one. The arrest has dev
  panel buttons (HEAT > ARREST); the sneeze, the liquidation drag and the
  money gun are fired from the dev panel's event / stunt pages where they
  exist, otherwise played for real. Turn every ScreenGui off before capturing (the HUD reads as a UI
  screenshot at 256 px).
- Faces are Roblox avatars: pick bundles with readable, expressive faces for
  the foreground characters. Use the slim body type for women NPCs (owner's
  taste note).
- Text in the display face (Luckiest Guy), white with a gold second word or a
  gold underline, on a navy band if the background is busy. No grey text.
- Test every one at 256 px wide on a phone before upload. If the subject is
  not clear at that size, crop tighter; do not add text to explain it.

**Icon** (512 x 512, a separate job): the bull's head or the SS monogram, gold
on navy, no text.
