# THE BACK NINE: the Blender models (batch 18, 2026-10-16)

**What this is.** Phase A of docs/MINIGOLF_DESIGN_2026-10-16.md (§6, §7). It covers 19 models and 77 MeshParts. They are built, self-reviewed and uploaded. They are **not** imported into Studio, and **no code is wired**. Nothing is live, and the publish hold still applies.

- **Script:** `assets/blender/props/golf_course.py`. Rebuild everything with `blender -b -P assets/blender/props/golf_course.py`, or name models after `--`.
- **Bundle:** `assets/export/Golf/_BrokeStreet_Golf.fbx` (19 props, 77 MeshParts, 0.58 MB). It was made with `blender -b --python assets/blender/bundle.py -- Golf GLF_Windmill GLF_Putter ...` (all 19 names).
- **Upload:** under the group as **asset 77801111414593**, recorded in `assets/uploaded.json`.
  - An earlier upload of the same bundle, 125814531177445, is superseded and marked so in the log. Its rail screws were still bevelled. Do not use it.
- **Previews:** `assets/preview/GLF_*.png`. Extra views:
  - `GLF_Windmill_15studs`, `_back`
  - `GLF_Putter_head`, `_scale`
  - `GLF_TeeMat_course`
  - `GLF_ShredPit_low`
  - `GLF_Loop_course`
  - `GLF_LiftFront_course`
- **Contact sheet:** `docs/mockups/minigolf/models_sheet.png`.
- **Colormaps:** `assets/colormap/GLF_*.json`.
  - `src/shared/PropColors.luau` is **not** regenerated yet, because `src/` was off limits in phase A. Phase C step 1 does it.
- **`assets/import_props.luau` is already extended:**
  - the PROPS prefixes;
  - the PIVOTS, including two new rule forms: `"<part>@bottom|@top"` and a `Vector3` offset;
  - `_BrokeStreet_Golf` in IMPORT_NAMES.

## 0. Frames and conventions (read first)

- **Every model has an authoring origin** (§1). All the numbers below are in the **Roblox frame of that origin**: +Y up, front = −Z.
- **The importer sets each Model's WorldPivot to that origin.** So `model:PivotTo(worldCF)` puts the origin at `worldCF`.
- **REF = the part whose bounds centre is listed.** Use `PropMesh.clone(name, REF, REFcentre)`; the copy then has its pivot at the authoring origin.
- **Imported MeshParts carry a baked −90° X rotation** (import trap 2).
  - **Never** use a mesh part's own LookVector or UpVector as an axis.
  - Every axis below is a **model** axis: the pivot CFrame's axes.
- **Placing on the course.** The course frame is u = +X, v = +Z, and `world = (−54 + u, y, −25.5 + v)`. The felt top is y 0.2.
  - **Unrotated:** the windmill, ramp, pit, loop, funnel-in, chair rail, and the tee mats on holes 1–3.
  - **Turned:**
    - The funnel-out is `CFrame.Angles(0, math.pi, 0)`.
    - The lift front is `CFrame.Angles(0, math.rad(90), 0)`. Its front (−Z) then faces −X, toward the tee.
    - The tee mats on holes 4–5 are turned 90°.
    - The rack, the board and the ball return face +X with `CFrame.Angles(0, -math.pi/2, 0)`.
- **SurfaceGuis.** Every text panel is a mesh part with a flat face. Because of the baked rotation, put each SurfaceGui on an **invisible Part** laid over the face listed in §2. Make it 0.01 in front, with `Face = Front` on a Part whose front is the listed normal. This is the RSS_Sign / batch 17 pattern.
- **Physics.** Everything is inert: no collide, no query, no touch. The felt slabs and the hidden walls are Parts from the code (design §1.3).

## 1. The models

Tris are counted after the bevel. Every model is under 5k.

### GLF_Windmill (hole 2), 3172 tris
- **Origin:** base bottom centre. Course (u 9.0, v 11.4), **floor** y 0 → world (−45, 0, −14.1). Unrotated: the front faces the tee (south).
- **Size:** base 4.5 × 2.0 × 2.0. The tunnel is an arch x ±0.6, 1.0 tall: straight to 0.4, then r 0.6. Tower to 4.6, roof to 5.6, blade tips to 6.11.

| Part | Colour | Notes |
|---|---|---|
| `GLF_WM_Base` | navy | **REF**, centre (0, 1.0, 0) |
| `GLF_WM_Trim` | rail white | cornice, quoins, arch rings front and back, tower bands, door and window frames, the fixed axle housing |
| `GLF_WM_Glass` | LED dark | the door (back) and the two windows (sides) |
| `GLF_WM_Tower` | navy | tapered octagon |
| `GLF_WM_Ticker` | LED dark | SurfaceGui (§2) |
| `GLF_WM_Roof` | brass | octagonal cone |
| **`GLF_WM_Hub`** | rail white | **moving**: the hub disc and 4 spars. Centre exactly (0, 3.2, −1.2) = the axle. |
| **`GLF_WM_HubNotes`** | note green 207,227,196 | **moving**: 12 notes, each 1.35 × 0.55, 3 per blade, fanned −5/0/+5°, stepped out along the blade. The bull silhouette is in this part too. |
| **`GLF_WM_HubPrint`** | print green 46,90,58 | **moving**: each note's border, medallion and two corner blocks. No numbers, no portrait. |

**The motion:**
- All three hub parts turn together about the **model's Z axis through the axle**. They are anchored; set all three each frame from their home CFrames:
  ```lua
  local P = CFrame.new(axleWorld)                -- hub.Position at build time
  local R = P * CFrame.Angles(0, 0, phi) * P:Inverse()
  for _, p in hubParts do p.CFrame = R * home[p] end
  ```
  (For an unrotated model, model Z = world Z.)
- **A positive `phi` about +Z is clockwise as seen from the tee.**
- **The blades are authored as an X:** each blade is 45° from straight down, so the tunnel is open at rest.
  - Turn the hub by `phi = bladeAngle(T) − π/4`, where `bladeAngle` is one blade's angle from straight down, clockwise from the tee.
  - When a blade points straight down, its tip (the outer note's corner) is at y ≈ 0.29.
- **Tip radius** 2.91. The blade plane is z −1.2 (course v 10.2). The notes' back faces clear the base front by 0.19.

### GLF_Putter: THE EXECUTIVE PUTTER, 876 tris
> **2026-10-17: re-exported RIGHT-HANDED in batch 19** (asset 130269878483064, docs/notes/BLENDER_BATCH19_2026-10-17.md §1.12, §3.12). The face and the navy insert now look **+Z**. `PTR_HeadCentre` is at (−1.240, −2.776, **+0.110**) and the insert at z **+0.113**; everything else below is unchanged. Golf.luau's marker read must drop its Z negation (use `math.abs`) when that bundle is imported. Where this section says "the face looks −Z", read +Z.

- **Origin:** the grip point = `PTR_Hand`.
- **The shaft** runs down at a **70° lie** toward model −X. The sole is flat, the face looks −Z, and the head lies along X (toe at −X).
- **Length:** 3.2 overall, x −1.59…0.17, y −2.91…0.32.

| Part | Colour | Notes |
|---|---|---|
| `PTR_Grip` | grip black | **becomes the Tool's `Handle`** (rename it; see the deviations) |
| `PTR_GripBand` | navy | band and end cap |
| `PTR_Shaft` | chrome (Reflectance 0.3) | with a hosel bend |
| `PTR_Head` | brass | blade 0.70 × 0.26 × 0.22 with rounded toe and heel and a back flange; head centre (−1.24, −2.753, 0) |
| `PTR_FaceInsert` | navy | the milled face insert |
| `PTR_HeadLine` | rail white | the sight line, on the top of the blade and over the flange |
| `PTR_Hand` | marker | 0.02 cube at **(0, 0, 0)** → `PTR_Hand` attachment |
| `PTR_HeadCentre` | marker | 0.02 cube at **(−1.240, −2.776, −0.110)** = the face centre → `PTR_HeadCentre` attachment |

**Building the Tool:**
- Rename `PTR_Grip` to `Handle`.
- Create the two Attachments in `Handle` at the markers' world positions, then destroy the markers.
- Weld the rest to `Handle`, unanchored and massless.
- `Tool.Grip`: calibrate it by measuring at ADDRESS, as design §4.4–4.5 says.

### GLF_Ball, 296 tris
- **Origin:** the centre. ⌀ 0.4; the ball rests with its centre at y 0.4.
- **Parts:**
  - `GLF_BallBody` (**REF**, white): recolour it per golfer.
  - `GLF_BallLine` (navy): an alignment band round the **model X axis**, so it is a ring in the Y-Z plane. Orient the ball so X is perpendicular to the roll, then spin about X by distance / 0.2. The band then tumbles visibly.

### GLF_Cup, 384 tris
- **Origin:** the rim centre, **flush with the felt top** (y 0.2).
- **Parts:**
  - `GLF_CupCollar` (felt, **REF**, centre (0, −0.1, 0)): a 1.0 × 1.0 × 0.2 felt block with an r 0.47 round hole. **The felt slab only needs a plain 1.0 square cut** (four Parts around it), with no CSG.
  - `GLF_CupLiner` (white): ring r 0.42–0.47, y −0.12…+0.004.
  - `GLF_CupWell` (dark): a solid cup, r 0.42 inside, floor at y −0.27.

### GLF_Flag, 280 tris
- **Origin:** the pole foot. Stand it on the well floor: cup origin − 0.27.
- **Parts:**
  - `GLF_FlagPole` (white, **REF @bottom**): r 0.03, 2.4 tall, with a top knob to 2.47.
  - `GLF_FlagCloth` (navy): 0.6 × 0.4 × 0.024, centre (0.33, 2.17, 0), flying to +X.
- **The lift:** both parts move +0.6 in Y together, as a tween.

### Rail kit
In every rail piece the bar is navy, 0.27 tall; the white cap sits on top, 0.03, so the top is 0.30 above whatever the rail stands on.

- **`GLF_RailStraight`** (272 tris)
  - Origin: the bar centre bottom. 2.0 (X) × 0.25 × 0.30.
  - `GLF_RailStraight` (**REF**, centre (0, 0.135, 0)), `GLF_RailCap` (white), `GLF_RailScrews` (brass, x ±0.6).
  - **Stretch on X** to fit a run. A uniform X scale is fine; the screws stretch slightly.
  - If a rail stands on bare floor rather than on the felt, scale Y by 0.5/0.3 so its top is still 0.5.
- **`GLF_RailPost`** (224 tris)
  - Origin: bottom centre. 0.35 sq, 0.42 tall with the pyramid cap.
  - `GLF_RailPost` (**REF**) and `GLF_RailPostCap` (white).
- **`GLF_RailBend45`** (456 tris)
  - Origin: **the centre of curvature**. The centreline is an arc of r 0.5 from (0, ·, −0.5), turning 45° toward +X. The inner face is r 0.375 and the outer r 0.625.
  - `GLF_RailBend45` (**REF**, centre (0.218, 0.135, −0.447)) and `GLF_RailBendCap`.

### GLF_TeeMat, 672 tris
- **Origin:** the mat centre on the felt (y 0.2).
- **Size:** 1.8 (X, across the lane) × 1.0 × 0.057.
- **Parts:**
  - `GLF_TeeMat` (tee turf 30,72,47, a darker pad than the felt; **REF**)
  - `GLF_TeeMatEdge` (navy)
  - `GLF_TeeMatDots` (white, at x −0.5 / 0 / +0.5 = the three tee spots)

### GLF_TeePlaque, 432 tris
- **Origin:** the floor under the stake. The stake foot is at (0, 0, 0.04); the importer's pivot is `GLF_PlaqueStake@bottom`.
- **Parts:**
  - `GLF_PlaqueStake` (walnut, **REF**, centre (0, 0.4, 0.04))
  - `GLF_PlaqueBack` (walnut)
  - `GLF_PlaqueFace` (navy, SurfaceGui; tilted back 25°)

### GLF_Ramp (hole 1), 116 tris
- **Origin:** the rear (entry) bottom centre, on the felt. Course (14.0, v 12.9), y 0.2 → world (−40, 0.2, −12.6). Unrotated: the ball runs −Z.
- **Shape:** it rises to **0.5 at the lip, at z −1.3** (v 11.6), about 21°. 3.5 wide.
- **Parts:**
  - `GLF_RampWedge` (navy, **REF**, centre (0, 0.248, −0.653))
  - `GLF_RampFelt` (felt top)
  - `GLF_RampLip` (white stripe on the lip edge and the top of the lip face)

### GLF_ShredPit (hole 1), 3096 tris
- **Origin:** the tray's top centre, **flush with the felt top**. Course (14.0, v 10.5), y 0.2 → world (−40, 0.2, −15.0).
- **Size:** 3.5 × 2.2, 0.2 deep. The felt has a gap there; the shred surface is −0.15 (spec).
- **Parts:**
  - `GLF_PitTray` (steel, **REF**, centre (0, −0.1, 0))
  - `GLF_PitBed` (paper shade 196,198,190)
  - `GLF_PitShreds` (paper white): about 155 curled strips, double-sided
  - `GLF_PitShredsMoney` (note green): about 77 shredded notes

### GLF_Loop (hole 3), 2424 tris
- **Origin:** the felt top under the ring centre. Course (3.25, v 11.4), y 0.2 → world (−50.75, 0.2, −14.1). Unrotated.
- **The ring** lies in the model Y-Z plane. Its centre is (0, 1.4, 0), i.e. world y 1.6, and the track surface is at radius 1.4, so the ball's centre rides at r 1.2.
- **The track path:** the ball enters running −Z at **x −0.25**, rides up the −Z side, goes over the top, and leaves at **x +0.25**. The sidestep is linear in angle.
- **Track width** is 0.9 up the ring and narrows to 0.5 near the floor, so the way in and the way out never overlap. The track ends just above the felt.
- **Parts:**
  - `GLF_LoopTrack` (felt)
  - `GLF_LoopRails` (white)
  - `GLF_LoopStand` (white gantry; posts at x ±0.98, outside the channel rails; **REF @bottom**, centre (0, 1.5, 0))
  - `GLF_LoopPlaque` (navy, `=A1+1` SurfaceGui, facing +Z toward the tee)

### GLF_Funnel (hole 3), 544 tris
- **Origin:** the throat centre on the felt. The throat is 1.2 wide at z 0; the mouth is 5.5 wide at z +1.5. The rails stand **outside** the wall lines, so their inner faces are the physics walls.
- **Placement:**
  - Funnel in: course (3.25, v 12.9), unrotated.
  - Funnel out: course (3.25, v 9.9), turned π.
- **Parts:** `GLF_Funnel` (navy, **REF**, centre (0, 0.135, 0.647)), `GLF_FunnelCap` (white), `GLF_FunnelScrews` (brass).

### GLF_LiftFront (hole 4), 2600 tris
- **Origin:** the floor centre of the door plane, on the felt. Course (4.2, v 2.25), y 0.2 → world (−49.8, 0.2, −23.25), turned +90° about Y.
- **Size:** 4.0 (X) × 3.2 × 1.0. The opening is x ±0.7 and 2.2 tall.
- **Parts:**
  - `GLF_LF_Wall` (navy; jamb and header bodies)
  - `GLF_LF_Frame` (steel: face bands, cornice, sill, panel bezel; **REF**, centre (0, 1.6, 0))
  - `GLF_LF_Panel` (LED dark, SurfaceGui)
  - `GLF_LF_Button` (brass call button)
  - **`GLF_LF_DoorL`** (door steel, centre (+0.37, 1.115, 0))
  - **`GLF_LF_DoorR`** (centre (−0.37, 1.115, 0))
- **The motion:** for gap g (0…1.4), move DoorL by **+g/2 along model X** and DoorR by −g/2. The leaves slide into the jambs and are hidden there when open.
- **After the +90° yaw**, model +X is world −Z (course −v). So DoorL opens toward the south.

### GLF_ChairRail (hole 5), 768 tris
- **Origin:** the slot centre on the felt. Course (12.0, v 2.25), y 0.2 → world (−42, 0.2, −23.25). Unrotated.
- **The slot** runs along Z, 3.6 long, with end stops at z ±1.76.
- **Parts:**
  - `GLF_RailSlot` (steel, **REF @bottom**)
  - `GLF_RailSlotGroove` (dark)
  - `GLF_HRPost` (white, at z +2.25, which is v 4.5, the walkway)
  - `GLF_HRPanel` (navy, HR SurfaceGui, facing −X toward the tee)
- **The chair:** the existing office chair at 0.8 scale. It slides along **model Z**, with its base centre between z −1.0 and +1.0 (v 1.25…3.25).

### GLF_ProShop, 2396 tris
- **Origin:** the floor centre of the 1.0 × 1.0 footprint. World (−37.3, 0, −8.9), facing +X. 2.9 tall (see the deviations).
- **Parts:**
  - `GLF_RackStand` (navy bin, 1.0 tall; **REF**, centre (0.2, 0.48, 0.18))
  - `GLF_RackRim` (brass rims)
  - `GLF_RackPutters` (chrome shafts)
  - `GLF_RackGrips` (black)
  - `GLF_RackBands` (navy)
  - `GLF_RackBucket` (steel wire bucket)
  - `GLF_RackBalls` (12 white balls)

### GLF_Board, 1388 tris
- **Origin:** the floor centre. World (−37.7, 0, −11.5), facing +X. 4.2 × 5.2.
- **Parts:**
  - `GLF_BoardPosts` (walnut: posts, low rail, back panel; **REF**, centre (0, 2.525, 0))
  - `GLF_BoardFace` (navy, SurfaceGui 504 × 300)
  - `GLF_BoardHeader` (navy, SurfaceGui)
  - `GLF_BoardTrim` (thin brass frames)
  - `GLF_BoardCap` (walnut, pitched)

### GLF_BallReturn: INTERNAL MAIL, 768 tris
- **Origin:** the floor centre. World (−37.4, 0, −23.7), facing +X. 0.84 × 1.0 × 0.64.
- **Parts:**
  - `GLF_ReturnBox` (steel, sloped top; **REF**, centre (0, 0.539, 0))
  - `GLF_ReturnBase` (navy plinth and slot lip)
  - `GLF_ReturnSlot` (dark, 0.5 × 0.44, on the slope, centre y 0.943)
  - `GLF_ReturnLabel` (white, SurfaceGui)

## 2. SurfaceGui faces (model frame: face centre, size, outward normal)

| Model / part | Face centre | Size (w × h) | Normal |
|---|---|---|---|
| `GLF_WM_Ticker` | (0, 1.60, −1.05) | 3.0 × 0.32 | −Z |
| `GLF_LF_Panel` | (0, 2.72, −0.48) | 1.1 × 0.44 | −Z |
| `GLF_LoopPlaque` | (0, 3.19, +0.025) | 1.1 × 0.36 | +Z |
| `GLF_HRPanel` | (−0.09, 0.86, 2.25) | 0.52 (along Z) × 0.34 | −X |
| `GLF_PlaqueFace` | (0, 0.877, 0.004) | 0.84 × 0.44 | (0, 0.423, −0.906): tilted back 25° |
| `GLF_BoardFace` | (0, 3.10, −0.01) | 3.4 × 2.02 | −Z |
| `GLF_BoardHeader` | (0, 4.55, −0.01) | 3.4 × 0.62 | −Z |
| `GLF_FlagCloth` | (0.33, 2.17, ±0.012) | 0.6 × 0.4 | ±Z (both sides) |
| `GLF_ReturnLabel` | (0, 0.58, −0.312) | 0.6 × 0.24 | −Z |

## 3. Colours (PropColors after regeneration; SmoothPlastic unless noted)

| Key | RGB | Used on |
|---|---|---|
| navy | 27,39,80 | the windmill base and tower, rails, lift wall, mat edge, plaques, flag cloth, board face |
| felt | 46,107,69 | `GLF_CupCollar`, `GLF_RampFelt`, `GLF_LoopTrack` (matches the felt Parts) |
| rail white | 233,237,246 | rail caps, windmill trim and hub, the loop stand and rails, the pole, the sight line, labels |
| brass | 170,118,46 | windmill roof, putter head, rail screws, rack rims, board trim, lift button. Small amounts only. |
| walnut | 92,58,34 | board posts and cap, plaque stake and back |
| note / print | 207,227,196 / 46,90,58 | banknotes, shredded notes / the note print |
| tee turf | 30,72,47 | tee mat |
| steel / door steel | 150,158,170 / 196,202,212 | lift frame, tray, slot, bucket, ball return / lift doors |
| LED dark / hole dark | 14,18,26 / 18,20,26 | ticker, LED panel, windmill glass / cup well, slots |
| chrome | 209,213,219, Reflectance 0.3 | putter shafts |
| grip black | 22,22,24 | grips |

The code recolours only `GLF_BallBody`, per golfer: white, navy, teal, coral, lemon, lilac, mint, slate.

## 4. Studio import (phase C, EDIT mode)

1. **Regenerate PropColors:** `python assets/propcolors.py`. This writes `src/shared/PropColors.luau`; let Rojo sync it.
2. **Load the bundle** in the command bar (no Import 3D click):
   ```lua
   local m = game:GetService("InsertService"):LoadAsset(77801111414593)
   m.Name = "_BrokeStreet_Golf"
   m.Parent = workspace
   ```
3. **Split it:** paste all of `assets/import_props.luau` into the command bar. Expect 19 new PropLibrary models, **77 parts**, `MISSED 0` and no UNCLAIMED:

   | Model | Parts | | Model | Parts |
   |---|---|---|---|---|
   | GLF_Windmill | 9 | | GLF_TeePlaque | 3 |
   | GLF_Putter | 8 | | GLF_Ramp | 3 |
   | GLF_Ball | 2 | | GLF_ShredPit | 4 |
   | GLF_Cup | 3 | | GLF_Loop | 4 |
   | GLF_Flag | 2 | | GLF_Funnel | 3 |
   | GLF_RailStraight | 3 | | GLF_LiftFront | 6 |
   | GLF_RailPost | 2 | | GLF_ChairRail | 4 |
   | GLF_RailBend45 | 2 | | GLF_ProShop | 7 |
   | GLF_TeeMat | 3 | | GLF_Board | 5 |
   | | | | GLF_BallReturn | 4 |

4. **Check** `#ServerStorage.PropLibrary.GLF_Windmill:GetChildren() == 9` (and the rest).
   - Check `PropLibrary.GLF_Windmill:GetPivot().Position` against the base bottom centre (y = the lowest Y).
   - Then **save the place**. Imports live only until she saves.
5. **Look:** run `tools/build_golf.luau` (phase B) in Edit. Then measure, as design §7 phase C step 2 says:
   - the hub axle at world (−45, 3.2, −15.3);
   - the lowest tip at 0.29 when a blade is down;
   - the door travel at 0.7 a leaf;
   - the loop's ring centre at y 1.6 with r 1.2 at the ball centre;
   - the putter's `PTR_HeadCentre` against the ball.
6. **Put the Edit camera back** if you captured anything.

## 5. Deviations from the spec (§6)

1. **More parts than the table, one per colour.** A MeshPart has one colour, so:
   - The windmill hub is three moving parts. `GLF_WM_Hub` is the frame and the axle REF; `GLF_WM_HubNotes` and `GLF_WM_HubPrint` turn with it. The table asks for one part.
   - Added parts: `GLF_WM_Trim`, `GLF_WM_Glass`, `PTR_GripBand`, `PTR_FaceInsert`, `PTR_HeadLine`, `GLF_CupWell`, the rail caps and screws, the tee-mat edge and dots, `GLF_PlaqueBack`, `GLF_RampFelt` / `GLF_RampLip`, `GLF_PitBed` / `GLF_PitShredsMoney`, `GLF_LoopRails` / `GLF_LoopPlaque`, `GLF_LF_Wall` / `GLF_LF_Button`, `GLF_RailSlotGroove` / `GLF_HRPanel`, and the rack's rims, bands, grips and balls.
2. **The putter's grip is `PTR_Grip`, not `Handle`.** The importer claims parts by prefix, so the code renames it when it builds the Tool. The two attachment points ship as marker cubes, to be converted.
3. **`GLF_CupCollar` is new.** It lets the felt take a square cut instead of a round one.
4. **`GLF_Funnel` is a new model.** The spec draws the funnels as ordinary rails; the brief asked for one.
5. **The windmill blades are authored as an X (45°).** The hub phase is therefore `bladeAngle − π/4`.
6. **THE PRO SHOP is 2.9 tall, not 1.4.** The bin is 1.0 tall, but the three putters are the Tool's real 3.2 length, grips up. That way the rack reads as where the putter comes from. The footprint is still 1.0 × 1.0.
7. **Tris over the per-model targets, all still under 5k:**

   | Model | Tris | Target |
   |---|---|---|
   | putter | 876 | 700 |
   | cup | 384 | 250 |
   | flag | 280 | 250 |
   | straight rail | 272 | 200 |
   | rail post | 224 | 200 |
   | bend | 456 | 200 |
   | tee mat | 672 | 150 |
   | plaque | 432 | 150 |
   | shred pit | 3096 | 3k |
   | lift front | 2600 | 1.5k |
   | chair rail | 768 | 300 |
   | rack | 2396 | 2k |
   | board | 1388 | 800 |
   | ball return | 768 | 300 |

   The rails tile, so for about 75 straight segments budget about 20k tris for the course's rails. The screws are already unbevelled.
8. **Two loop details the spec does not give:** the loop's track narrows to 0.5 near the floor, and it has a gantry rather than "two legs". This keeps the way in and the way out apart, and gives the `=A1+1` plaque a place facing the tee.

## 6. Self-review notes

- **The windmill:**
  - From the tee at 15 studs (`GLF_Windmill_15studs`) it reads as a windmill: navy tower, brass cone, X of sails.
  - The sails read as money: pale green notes with a dark border, a medallion and a bull. The backs of the notes are plain.
- **The putter** is the right length at a 5-stud body (`GLF_Putter_scale`). The brass blade, navy insert and sight line read at close range.
- **The shredder** reads as a tray of curled strips with green note shreds in it. It is weakest from very low angles, where the strips merge.
- **Gold stays rare:** brass appears only on the roof, the putter head, the screws, the rims, the thin board frames and one button.
- **Content:** nothing tobacco, alcohol, drug, weapon or gambling related; screened before upload. The notes are a made-up STONK note with no numbers and no real currency or portrait.
