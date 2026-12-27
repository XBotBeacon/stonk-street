# Mobile, gamepad and low-end checklist (S4, 2026-10-05)

LAUNCH_AUDIT P1-8 (mobile pass) and P2-1 (gamepad), plus the platform audit's
six follow-ups. **Written and syntax-checked (lune). Studio NOT run, nothing
measured, nothing published.** Every number below that says "should" is a
prediction from the code. Section 3 lists what to measure.

Fast way to test without a device: in Studio, run the client and in the
command bar (client side) set
`game.Players.LocalPlayer:SetAttribute("BS_ForceInput", "touch")` (or
`"gamepad"` / `"keyboard"`). Every hint, touch pad and touch layout re-runs as
if that were the device. Use the Device Emulator for the real thumbstick,
jump button and notch.

## 1. Every bind, and how each device does it now

| What | Keyboard | Gamepad | Touch | Where |
|---|---|---|---|---|
| Phone | P | **D-pad up** (new) | tap the peek strip (it existed); the strip now sits left of the jump button | UI/Phone |
| Phone, put away | P, the notch, the home bar | **B** (new), D-pad selection inside | notch / home bar / back, now with 44 px pads | UI/Phone |
| THUMP / THE CHANT | T | **LB** (new) | THUMP button and THE CHANT pill, 44 px pads; pill and list move to the right edge | UI/ChantPad, Mechanics.client |
| Chant emotes | click | D-pad selection | list is taller on touch (>= 44 px rows on a 390-tall phone) | UI/ChantPad |
| Once-a-day stunt | G | **RB** (new) | the chip (already clickable); moves to the right edge on touch | Stunts.client |
| PA chooser close | Esc / G | **B** / RB (new), D-pad selection starts on line 1 | CANCEL | Stunts.client |
| Newspaper page | R | **D-pad right** (new) | **on-screen PAGE button** (new, CAS touch button, navy/gold) | Interact.client |
| Chair spin | left-drag | **hold D-pad left/right** (new) | **SPIN L / SPIN R hold buttons** (new) | ChairRide.client |
| Terminal close | E / Esc / CLOSE | **B** (new); selection starts on LONG | CLOSE, 44 px pad | TradingTerminal.client, UI/Terminal |
| Desk shop close | Esc | **B** (new); selection starts on the first card | **a visible CLOSE pill** (new; there was none) | UI/DeskShop |
| Vending machine close | Esc / CLOSE | **B** (new) | CLOSE, 44 px pad | UI/MachinePanel |
| Menu | mouse | **selection on every screen, B = back** (new) | sliders get a 44-logical hit band | UI/Menu |
| Phone call choices | click | selection jumps to the first answer | 44 px pads | UI/CallCard |
| SAY IT, ADD MARGIN, VERA, POST BAIL, REDEEM | click | selection | 44 px pads | Mechanics.client, BossBar, Vera, HUDPanel, ShopKit |
| Eat a snack | click | RT (Roblox tool) | tap; the line now says which | Purchases.client |
| E / F prompts | E / F | X / **Y** for every prompt not on E | tap the prompt | InputPolish.client, Stations, Interactables |
| Dev panel | F2 | — | — | dev only, left alone |

Hold durations (all fine on touch, unchanged): carry 0.4, tip the waiter 0.6,
look inside 0.3, stations 0.3, raccoon 0, Interact's per-kind `hold`.
Prompts authored in the place file (the "Your PC" terminal prompts) cannot be
read without Studio; InputPolish moves any non-E one to ButtonY at runtime.

## 2. What changed

New:
- `client/UI/InputHints.luau` — device mode (PreferredInput, falls back to
  LastInputType), glyphs (keyboard layout aware; Xbox names, PlayStation names
  when the pad reports ButtonCross), `hint` / `bindText`, the action table
  (one key -> pad map), `hitPad` (invisible >= 44 px touch target in SCALE),
  gamepad `focus`/`unfocus` + a gold selection ring, `safeInsets` (probe
  ScreenGuis: None vs DeviceSafeInsets), `thumbZones` (reads Roblox's TouchGui,
  falls back to the PlayerModule's geometry), `styleTouchButton` (CAS buttons
  in navy/gold).
- `client/UI/Quality.luau` — LOW EFFECTS state: the menu setting OR Roblox
  graphics level 1-3 (Automatic does not count).
- `client/InputPolish.client.luau` — prompts off E -> ButtonY; LOW EFFECTS
  cuts: particle Rate x0.35, light Shadows off, every even `Laser<n>` beam
  hidden, NpcRole hypeman / sunbather duplicates (`_2`, `_3` …) hidden with
  LocalTransparencyModifier. All local, all restored when it turns off,
  server re-writes are caught and re-cut.

Safe area (notches): HUD was already safe (`IgnoreGuiInset = false` =
CoreUISafeInsets). The canvases are sized from the camera, so instead of
flipping ScreenInsets (which would have overflowed every canvas by the inset)
they read `InputHints.safeInsets()`: the Terminal shrinks its shell clear of
left/right/bottom insets (not under `debugViewport`), the Menu adds the wider
side inset to its margin, the Phone adds right/bottom insets to its margin.
Not done: Alerts, Stunts, DeskShop, MachinePanel, CallCard (centred or
full-bleed; see section 3).

LOW EFFECTS setting: `Save.luau` DEFAULT_SETTINGS + new-profile template get
`lowFx = 0` (sanitise / setSetting already loop over the defaults). Menu
SETTINGS has a fourth slider, LOW EFFECTS, two stops AUTO / ON (the real
slider component; panel 190 -> 240, narrow 232 -> 290). MenuController applies
it on change and on every ProfileSync.

## 3. Measure in Studio (Device Emulator), after a sync

Sizes: **iPhone 14 landscape 844x390** (notch), **iPhone SE 667x375**,
**Pixel 7 915x412**, **iPad 1024x768** and **1393x841** (her window, keyboard).
Run each with the emulator, and once with `BS_ForceInput` on desktop.

Touch (each at 844x390 and 667x375):
1. Every `S4_TouchPad`: AbsoluteSize >= 44x44 real px and its rect is not
   covered by a sibling with a higher ZIndex (tap it, see it fire). Pads in
   the phone (notch grows down, home bar grows up) must not be clipped to
   nothing by the phone screen's ClipsDescendants.
2. Phone peek strip: right edge left of the JumpButton's AbsolutePosition.X
   (expect ~8 px gap); its height >= 44 (74 x 0.6 = 44.4 predicted).
3. THE CHANT pill (owner of the pass): above the jump button, right edge;
   the list's four rows each >= 44 px; neither under the jump button or the
   CAS buttons.
4. Stunt chip on the right at logical y 290: not overlapping the jump button,
   the PAGE / SPIN buttons, or the phone peek.
5. Paper PAGE and chair SPIN L / SPIN R buttons: visible, navy with gold
   edge, title white and readable; holding SPIN spins at a sane rate (tune
   `HOLD_RATE` in ChairRide, now 6.0).
6. Menu slider hit band (44 logical): at the 0.75 floor that is 33 px — check
   dragging works with a finger; if not, make the rows taller on touch.
7. Terminal at phone sizes with the notch: shell clear of the notch on both
   sides; CLOSE pad 44 px; **measure the small terminal controls that have no
   pad yet**: leverage steppers, stake pips, CHART | POSITIONS tab, per-row
   CLOSE in positions (L1b: 16 px rows on a phone). Anything under 44 px is
   the next job.
8. Menu at 844x390: rail nav items (narrow rail is 38 logical = 28 px), BACK,
   QUICK MATCH, shop cards' buy buttons, REDEEM — sizes >= 44, nothing in the
   notch (safeX margin).
9. DeskShop at 844x390: the new CLOSE pill fits between banner and clock,
   text >= 14 px, BANK still readable; tapping it closes; nothing else lost.
   Note: once closed there is still no way to reopen the shop for that phase
   (same as Escape today).
10. Vending machine, call card, VERA, BOSS FIGHT, SAY IT, POST BAIL: tap each.
    The call card sits bottom-centre and overlaps the left 40% thumbstick zone
    on a phone — check a thumb can still start moving at the card's left edge.
11. PA chooser on a 390-tall phone: predicted 528 logical tall at scale 0.75 =
    396 px > 390 — expect ~3 px clipped top and bottom. If so, drop ROW_GAP or
    ROW_H on short canvases.
12. Alerts toasts / event banner, HUD rail and BAIL: nothing important under
    the thumbstick zone (left 40%, bottom 2/3) or the notch.

Gamepad (Studio: plug a pad in, or the emulator's controller):
13. Each modal gets a gold ring on open: Menu (first control of the screen),
    Terminal (LONG), Phone (first app), DeskShop (first card), vending
    machine, PA chooser (line 1), call card (first answer). D-pad walks all
    controls; A presses.
14. B closes: phone, terminal, desk shop, machine, PA chooser; B is BACK on
    menu screens that have one. Check Roblox's own "B clears selection" does
    not eat it first.
15. LB thumps / opens THE CHANT; RB fires the stunt; D-pad up toggles the
    phone; D-pad right turns the paper; D-pad left/right spin the chair —
    and none of them fire while a menu has the selection.
16. Prompt glyphs: an F prompt shows Y, an E prompt X; two prompts on one
    desk both show.
17. LB / RB / D-pad do not clash with Roblox defaults on Xbox (and on a
    PlayStation pad the hints read L1 / R1 / CIRCLE).

Labels (keyboard / pad / touch):
18. "E   CLOSE" -> "B   CLOSE" -> "CLOSE"; "THUMP   T" -> "THUMP   LB" ->
    "THUMP"; phone key chip P -> D-PAD UP (chip widens to 84) -> hidden; stunt
    key box G -> RB -> TAP; chooser footer; paper footer; "Click/Tap/Press RT
    to eat it." All >= 14 px at 1393x841.

LOW EFFECTS:
19. Toggle the slider to ON: emitters' Rate drop to 35 %, Light.Shadows false,
    `Laser2/4/6/8` disabled during an elite stunt, NPC_HypeMan_2+ and
    NPC_Sunbather_2+ invisible. Back to AUTO: all restored exactly. Set
    Roblox graphics to 2 by hand: same as ON. Survives a rejoin (profile).
20. Confirm MenuController (and so ProfileSync) runs in the GAME place, or the
    saved setting will only apply in the menu place.

## 4. Known gaps (not done here)

- No gamepad way to drag the Menu sliders (selection lands on the band; left/
  right does not change it yet).
- On touch, the Theme button click sound does not play when the 44 px pad
  takes the tap (the pad sits over the button).
- Alerts / Stunts / CallCard / DeskShop canvases ignore the notch inset.
- Terminal's small controls (see 7) have no pads yet.
