# RSE2 — competitor reference

`RSE2_terminal.png` (1919×1011) — a screenshot of **Roblox Stock Exchange 2**,
supplied by Andrew on 2026-09-27 as a target for how polished and dense a
Roblox trading terminal can look.

> **This is somebody else's game.** Take the *principles* — density, hierarchy,
> semantic colour, pill/badge language, the empty-state discipline. Do not copy
> its branding, its wordmark, its exact palette or its copy. BrokeStreet's own
> look is still set by `../FRAMES.md` frame 05 and `docs/DESIGN_SYSTEM.md`; this
> raises the bar for *execution*, it does not replace the art direction.

Ignore the coloured performance overlay along the very top (Mem / CPU / GPU /
Sent / Recv / NetworkPing) — that is a debug HUD, not part of the game's UI.

---

## Layout — three columns under a chrome bar

```
┌──────────────────────────────────────────────────────────────────────┐
│ LOGO │ tab pills │ stat cards │ action buttons                       │  chrome
├────────────┬───────────────────────────────────┬─────────────────────┤
│  MARKET    │  ticker header + metadata row     │   ORDER TICKET      │
│  EXPLORER  │  timeframes + drawing toolbar     │   LONG / MARKET     │
│            │                                   │   margin + % chips  │
│  search    │            CHART                  │   order preview     │
│  chips     │            (dominant)             │   BUY button        │
│  tabs      │                                   │   positions         │
│  asset     ├───────────────────────────────────┤   account stats     │
│  rows      │  POSITIONS ORDERS FLOW P&L FEED…  │                     │
├────────────┴───────────────────────────────────┴─────────────────────┤
│ market open/close · day+clock · news wire status │  AI ask-anything  │  status
└──────────────────────────────────────────────────────────────────────┘
```

The chart is comfortably the largest element, same rule as frame 05 and
`DESIGN_SYSTEM.md` §4.

## What is worth stealing

**1. Semantic colour, used with discipline.** Near-black navy base. Green =
long / up / live. Red = short / down. Blue = selected or informational. Purple =
premium or locked tier. Gold = goals and premium. Nothing is coloured
decoratively — every colour means something, which is exactly the rule in
`DESIGN_SYSTEM.md` §2 that our build kept breaking.

**2. Labels are small, grey and letter-spaced; values are white and large.**
`SECTOR  TECHNOLOGY` · `MKT CAP  $244B` · `24H H  181.96`. This is how it stays
readable at that density, and it is the correct use of grey — grey for the
*label*, never for the *value*. Our mistake was greying the values.

**3. Pills and badges everywhere.** Timeframes, asset class tabs, the `STOCK`
tag, the `LIVE` badge, the `-9.87%` change chip, the price badge on the axis.
Fully rounded capsules for toggles, softly rounded rectangles for panels.

**4. The order ticket is a vertical funnel.** Direction (LONG) → order type
(MARKET) → size (margin box + 25/50/75/MAX chips) → **preview** → commit. The
`ORDER PREVIEW` block spelling out position size, quantity, fill, fee and
liquidation price *before* you commit is the single best idea in the shot, and
we have nothing like it.

**5. Empty states do work.** "No open positions — Pick an asset in the market
explorer, choose LONG or SHORT on the order ticket, then press BUY. Your live
P&L shows up here." It teaches instead of apologising.

**6. Onboarding lives inside the UI.** The `FIRST TRADE FOCUS` card sits in the
ticket where the action is, not in a modal that blocks the screen.

**7. Locked content is shown, not hidden.** `OMNI / VLT / HALO` are visible but
dimmed with a padlock and an `EXEC` tag; `OPTIONS · LV 15` and `NEWS 🔒` the
same. You can see what you are working toward.

**8. Live state is always on screen.** `OPEN · closes 3m 08s` bottom-left, a
`3s` candle countdown on the price axis, the current time pill on the time axis.
Time pressure is ambient rather than announced.

**9. Asset rows carry a sparkline.** Ticker + name + price + % + a tiny trend
line + a favourite star. Far more scannable than our text-only rail.

## Where BrokeStreet should deliberately differ

- **Do not chase its feature count.** It has ETFs, FX, futures, options, funds,
  a launchpad and an AI assistant. BrokeStreet is a **4-player co-op quota run**
  with one shared bank — depth belongs in the shared-bank tension and the Heat
  system, not in instrument variety.
- **Keep our five-minute day.** RSE2 is an idle/empire game (`DAY 45`); our
  round is 300 seconds and the UI has to make a *timer* feel urgent, not make a
  portfolio feel large.
- **Our palette is warmer.** Frame 05 is navy + **gold**; RSE2 leans blue and
  purple. Gold stays our money-and-focus colour.
- **Their density assumes a monitor.** Ours has to read on a phone too, and on
  an in-world CRT at 86×58 pixels.

## Concrete gaps this exposes in our terminal

Recorded as work, in rough priority order:

1. **No order preview.** No position size / quantity / fee / liquidation price
   before committing. This is the biggest single miss.
2. **No sparklines** in the asset rail.
3. **Metadata row is thin** — we show far less than sector / mkt cap / 24h
   high-low / volume / EPS / P/E / 52-day range.
4. **No drawing tools, no indicator legend chips** with their own settings and
   close buttons.
5. **No candle countdown** on the price axis.
6. **Locked-but-visible** treatment is not used anywhere, even though the shop
   and difficulty tiers are natural fits.
7. **Bottom tab bar is narrower** — RSE2 has POSITIONS / ORDERS / FLOW / P&L /
   FEED / HISTORY / NEWS.
