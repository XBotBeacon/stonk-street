# Mobile HUD brief: the facts (2026-10-14)

The owner played the GAME on an emulated iPhone (landscape) and sent four screenshots. Her verdict: "almost everything's too big", "the screen's so cluttered", "we need a better management system". She also asked for a proposal and a council.

## What she reported
1. The top bar (DAY / clock / quota band, SHARED BANK, Heat) is "kind of off-centered".
2. The DAY 1 phase card is "nowhere close to the middle of the phone screen", and "way too big". On desktop it's manageable; on mobile "it takes up everything... so disruptive to play".
3. The phone (GTA pull-up handset, bottom-right) is "really, really big". She wants it 50–75% of its current size on mobile.
4. A notification (an INBOX email card, OfficeComedy) sits under Roblox's own top-left buttons (menu / chat / mic) and overlaps other HUD pieces.
5. The trading terminal on mobile has Roblox's top-left buttons drawn over its header, and "looks nothing like it should be... kind of awful".
6. The hotbar (bottom-left, 54 px keys) is fine. She liked the held-item name. The flat basketball icon is fixed (3D pictures only now).

## Measured in Studio, emulated 844x390, touch
| Piece | Box (px) | Notes |
|---|---|---|
| HUD band (DAY, clock, quota) | 380x48 at x 216 | starts right of Roblox's buttons (bandL), so it's not centred |
| SHARED BANK | 170x48 at x 604 | |
| Heat | 170x49 under the bank | |
| News stack (1 row on phone) | 300x66, top-left under Roblox's buttons | |
| Phase card (DAY 1) | **495x219**, centre x **359** (screen centre 422) | 56% of the screen height, 63 px left of centre |
| Event banner / slam / arrest | 570x90 / 615x112 / 540x54, all centred at x 359 | the same 63 px offset |
| Phone, put away | 256 wide, 59 tall visible (scale 0.8 of a 320x600 handset) | her ask: 50–75%, so 128–192 wide |
| Phone, open | 192x360 (scale 0.6) | |
| Hotbar | 3 keys + BAG, 54 px each, 243 wide | she's fine with it |
| Call card | 352x137 | |
| Save status card | 347x144 | |

Device facts: an iPhone 14 is 844x390 points landscape, with a 47 pt notch inset on each side and 21 pt at the bottom. Roblox's top-left CoreGui buttons (Roblox menu, chat, voice) take about x 0–230, y 0–44 (GuiService.TopbarInset). The jump button is 70 pt at (W-95, H-90).

## Code map
- `src/client/UI/Screen.luau`: the compact rule (height < 600), compactGrid (band / rail / news column), screenSpace, fitRoot, jumpRect.
- `src/client/UI/Alerts.luau`: phase card, event banner, slam, toast, news, arrest. `_fitCanvas` uses a canvas UIScale; `_placeForScreen` has the compact branch.
- `src/client/UI/HUDPanel.luau`: band, bank, heat.
- `src/client/UI/Phone.luau`: the handset (scale 0.8 put away, 0.6 open).
- `src/client/OfficeComedy.client.luau`: the INBOX email card.
- `src/client/UI/Terminal.luau` and `TerminalLayout.luau`: the trading terminal.
- `src/client/UI/CallCard`, `SaveStatus.client.luau`, `Stunts` PABanner, and more: other pop-ups.
- Many systems pop things up on their own. There is no shared queue or priority, so on a phone they pile up.

## Rules she's set before
- See before build: mock in HTML, screenshot it with headless Chrome, review it yourself, get her yes, then port.
- Size and position in Scale. 13 px text that fits is fine; nothing under 11 real px on a phone.
- Gold must be rare. Navy + white text. Deadpan copy.
- Phones: hotbar bottom-left, GTA pull-up phone bottom-right; keep the bottom-right uncrowded.
- Desktop must not get worse.

## Off-centre diagnosis (10-14)
- From the code alone, the emulated path centres at 422. The measured 359 means the canvas width didn't match the area its root covered: a stale or real Studio viewport, or a gui still on DeviceSafeInsets (her build may predate the 10-12 screenSpace change). On a gui left on device insets, the root starts at x 47 and its centre lands 47 px off.
- **Fixed now:** Alerts `_fitCanvas` pins the canvas by its centre (AnchorPoint 0.5), on the emulated screen under a probe. Not run yet.
- **Same top-left canvas pattern, still to fix with the HUD work:** Menu (Menu.luau:4129), the Terminal canvas (Terminal.luau:540/:1999), the Stunts canvas (PABanner, Stunts.client.luau:103), DevPanel. DeskShop is worse: Scale(1,1) root with a UIScale, so its backdrop covers only 75% from the top-left (DeskShop.luau:184).
- **HUD band (HUDPanel.luau:585-656):** packed to the left by design (bandL to railX-8), and on a device `compactGrid` caps `right` at TopbarInset.Max.X-8. If that's ~230, the band collapses into the left quarter. Centred should mean: bar centre at vp.X/2, width 2*min(vp.X/2 - bandL, railX - 8 - vp.X/2), Bank pinned right.

## Her picks on notification style (10-14, docs/mockups/mobile_hud/notify.png)
1. **DAY start = A's title card**: no box, big Luckiest Guy "DAY 2", "THE OPENING BELL" kicker, thin gold rule, QUOTA + BELL IN line. "Amazing."
2. **Market events (and other pop-ups) = B's phone push**: light glass card with an app tile (MARKETS, red M), app name + time left, bold title, one body line.
3. Fallback for the DAY start if the title card doesn't work in-game: B's phone push from THE FIRM.
Rejected: A's breaking tape, every C slab, and the old pill/box style.
