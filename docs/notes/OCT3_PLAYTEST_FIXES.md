# The owner's first playtest of the October build (2026-10-03, evening)

She played it. These are her notes, split into five workers. Shared rules,
taste, the Studio lock and the resync workflow are exactly as in
`docs/notes/OCT3_BUILD_PLAN.md` — read it first and follow it. Never publish.

Her screenshots (read them with the Read tool; they are images):
`C:/Users/you/AppData/Local/Temp/claude/C--Users-you-OneDrive-Desktop-brokeStreet/246e2e82-9773-47ac-b003-5f5f9b5fbb67/images/`
- `1.png` the chimp (looks weird: a red stripe down its head and chest, blocky)
- `2.webp` the camera jammed against her avatar mid-trading (after THE ELEVATOR / a camera beat while she was running)
- `3.png` the same at settlement: camera stuck behind her (after THE GROUP PHOTO / bell while running)
- `4.png` ANOTHER MANGO — the laugh works; she loves it
- `5.png` THE MONEY BELT intern (looks weird: green, blocky PROP slabs)
- `6.png` "this dude has some weird thing on his head" — a white band across the face + chain (THE PUMP's gym bro sweatband, most likely)
- `7.png` THE GLOW UP shades on her avatar (look weird: grey slabs in a gold frame)
- `8.png` GERALD — EMPLOYEE OF THE MONTH label is huge

Her avatar is a furry black cat with a big fur collar — a good stress test for
anything worn on the head/face.

## W1 — bodies & Vera (Services/Bodies.luau, Mechanics.luau + client/UI Vera)
1. **THE SNEEZE flips the desk.** Keep the blown props, and add: the nearest
   desk flips (physics or a tweened tumble onto its side/back), everything on
   it scatters. Restored exactly at the bell. Must never trap or fling a player
   (CanCollide off for players via collision groups, or move them clear).
2. **VERA actually comes in.** Besides the terminal face, a little physical VERA
   — a smiley yellow sphere character — rolls/bounces around the floor while
   her tips are live: hops between desks, bounces off walls, sits on the desk of
   whoever she is tipping. When her face goes wrong, the sphere's face goes
   wrong too. Removed at the bell. Parts/mesh sphere + SurfaceGui face (Scale).

## W2 — GRR MONDAYS, REPLY ALL, TEXT FROM A (OfficeComedy.luau, Fortune/SetPiecesMemes for A)
1. **GRR MONDAYS gets the teddy bear** (it's the Ted 2 scene). The photographer
   is a TEDDY BEAR (Parts bear, Blender TODO) instead of the intern: it walks up,
   takes the photo. Then every player's screen shows a phone-style screen of
   the bear typing "GRR MONDAYS" into a FACEBOOK-LIKE app (an original, unbranded
   social feed — blue-ish header, no real logo or name; call it something like
   "FACEPLATE") with the cyan-inked player's headshot attached, and pressing
   SEND; then the post appears with likes. Reuse the game's phone UI
   (UI/Phone.luau) look, not a look-alike of a real app. Keep the TV card after.
2. **REPLY ALL "appears to not do anything"** — she fired it and saw nothing.
   Find out why (terminal not open? card behind something? only built when the
   terminal is open?). It must be seen: if the terminal is closed, pop it on the
   phone / as a top-right email toast. Measure it actually appears in the Client
   datamodel after the dev button.
3. **TEXT FROM A — "might not work, I can't tell."** Fire it, measure what the
   client shows, and make it legible: the text from "A" should arrive as a real
   message on the in-game phone (UI/Phone.luau) with a buzz, the ticker named,
   then a clear follow-up message after the move ("A WAS RIGHT…" / "A has changed
   their number."). Verify the price move actually lands on the named ticker.

## W3 — cameras & staging (OfficeDrills.client, Spectacle + client, OfficeComedy mango staging, SetPiecesMemes thingsToSay)
1. **Stuck camera.** After THE ELEVATOR (image 2) and at the bell's GROUP PHOTO
   (image 3), if the player was RUNNING when it began, the camera stayed jammed
   on her afterwards. Find every camera-taking beat (elevator, group photo,
   assemble shot, bullet time, tutorial film pattern for reference) and make
   restore bulletproof: restore CameraType/CameraSubject/FieldOfView, the
   humanoid's WalkSpeed/AutoRotate, and clear any CFrame lock — even if the
   player was moving, respawned, or the beat was interrupted. Test by starting
   each beat while the character is moving (set Humanoid:Move in the Client
   datamodel) and measure the camera state after.
2. **Framing scales with the crowd.** GROUP PHOTO and the ASSEMBLE SHOT: the
   camera distance/FOV must grow with the number of people so everyone is in
   frame (compute from the group's bounding box, not a fixed offset). Verify the
   math with 1, 4 and 8 stand-ins.
3. **ANOTHER MANGO staging:** the NPCs walk through a wall to reach the room.
   Stage it in the MIDDLE of the open floor instead (more visible); routes must
   not pass through walls or desks (use the clear-floor grid route planner).
4. **THINGS TO SAY:** the risk manager / mentor stands halfway INSIDE his
   flipchart presentation. Put him beside the easel, facing the interns, clear
   of it (measure: no overlap between his parts and the easel's).

## W4 — looks (NpcFactory / SetPieces chimp, StuntsFlex belt + pump, StuntsMemes glow up, Gerald label, Phone badge)
1. **The chimp looks weird** (image 1). Read how CHM_Chimp is built/coloured
   (PropLibrary mesh + PropColors / SetPieces) — the red stripe is probably a
   tie or a mis-coloured part. Make it read as a chimp in a little suit. If the
   mesh itself is the problem, fix colours/parts now and log a Blender TODO.
2. **THE MONEY BELT intern** (image 5): green slabs look weird. Make it read
   as cash: money-green notes with the PROP band, wrapped snugly around the
   torso/limbs (not floating slabs), the intern's own outfit visible at the
   edges. Smaller, layered stacks.
3. **The weird thing on his head** (image 6): THE PUMP gym bro's sweatband sits
   across the face. Put it on the forehead at hairline height, sized to the
   head — measure head bounds; also check any other worn Parts accessory added
   this week (cuffs, crown, sticker, shades) sits where it should.
4. **THE GLOW UP shades** (image 7) look like grey slabs. Make proper
   sunglasses: dark, slightly glossy lenses, thin gold frame, sized and placed
   from the head's face attachment so they fit any head, including furry/large
   ones. Same fix for any other face-worn item.
5. **GERALD's label is huge** (image 8): remove the name label (her
   preference: "or just don't give him a name") — or if it is also used
   elsewhere, make it small and world-scaled. Nothing zoom-scaling.
6. The phone badge now shows the real unread count (capped at 99) instead of
   "9+" (she read 9+ as an age rating). Measure a 2-digit count fits the badge.

## W5 — the news / TV (News.luau, WallDisplays, Config headline pools)
1. **More often.** The TV / LIVE news announcements should pop up a lot more —
   roughly every 20–35 s of trading, never two on top of each other.
2. **Funnier.** Write ~60 new headlines in the game's deadpan voice. Office and
   finance satire, inside jokes about the firm, the interns, Gerald, the chimp,
   the bull, the SEC, the vending machine, the printer, Vera, A, the raccoon,
   bad traders, fake gurus, the LARP crowd. PG-13. HARD LIMIT: nothing sexual
   and nothing involving minors in any way, ever — no jokes about it, not even
   framed as untrue (the owner asked; the lead declined it: it is not
   acceptable and would get the experience removed from Roblox). No real
   people or brands. No exclamation marks.
3. Make sure the bottom-left LIVE card and the phone's news app both show them.

## Finish line per worker
Your items done and measured in Studio (or honestly marked unverified), a
dated docs/notes/ISSUES.md entry at the top (below "## Open") headed
`## 2026-10-03 (playtest) — W<n>: <items>`, and a short final report.
