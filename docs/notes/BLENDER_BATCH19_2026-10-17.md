# Blender batch 19 (2026-10-17): the last visible placeholders, and a right-handed putter

**What this is.** Thirteen Blender models for the placeholders that were still Parts after batches 17 and 18
(docs/notes/ASSET_AUDIT_2026-10-15.md, "Placeholders players can still see"), plus THE EXECUTIVE PUTTER re-exported
right-handed. They are built, self-reviewed and uploaded. They are **not** imported into Studio and **no code is
wired**: §2 imports them, §3 switches the code (mesh first, the Parts stay as the fallback). Nothing is live until
both places are published, and the publish hold still applies.

- **Script:** `assets/blender/props/batch19.py`. Rebuild with
  `blender -b -P assets/blender/props/batch19.py [-- NAME ...]`.
  The putter is still in `assets/blender/props/golf_course.py` (`blender -b -P ... -- GLF_Putter`).
- **Bundle:** `assets/export/Batch19/_BrokeStreet_Batch19.fbx` (14 props, 49 MeshParts, 0.51 MB), made with
  `blender -b --python assets/blender/bundle.py -- Batch19 WST_Waistcoat MBT_Band MBT_BandSq NWP_Newspaper
  CRS_MeshTable CRS_MeshBoard CRS_MeshStool JET_MeshPost COV_MeshRibbon SPR_MeshHead HZT_Tape GNP_Nameplate SDC_Cap GLF_Putter`.
- **Upload:** under the group (`tools/roblox_assets.py check` passed first) as **asset 130269878483064**, recorded in
  `assets/uploaded.json`.
  - An earlier upload of the same bundle, **90173251067627, is superseded** and marked so in the log. Its waistcoat
    used the prefix `WTR_`, which the water cooler already owns (`WTR_Collar` would have clashed in PropColors).
    Do not use it.
- **Contact sheet:** `docs/mockups/blender_batch19_2026-10-17.png` (every model, its context views, and the putter
  before / after).
- **Colormaps:** `assets/colormap/<NAME>.json`. `src/shared/PropColors.luau` is **not** regenerated (src/ was off
  limits); §2 step 1 does it.
- **`assets/import_props.luau` is already extended:** the PROPS prefixes, the PIVOTS and `_BrokeStreet_Batch19` in
  IMPORT_NAMES.

**Skipped:**
- **VERA's sign.** There is nothing to replace: the owner had the sign removed on 2026-10-04.
  `MechanicsVera.luau:204-206` sets `self.sign, self.stick = nil, nil`, and `_placeSign` (:265) returns at once.
  The audit row is stale.
- **The EZ crown** (in the audit, not in this brief).

## 0. Frames and conventions (read first)

- Built like batch 17: one object per flat colour, and every model has a **REF part**. Its bounds centre (= the
  imported MeshPart's `Position`) is listed in the Roblox frame the Parts builder uses. Place a model with
  `PropMesh.attach(name, host, { ref = REF, at = AT })` (welded) or `PropMesh.clone(name, REF, REFcentre)` +
  `PivotTo` (anchored).
- Every number below is in the **Roblox** frame: +Y up, front = −Z. Imported MeshParts carry the baked −90° X
  rotation (import trap 2), so never read a mesh part's own axes or Size on world axes.
- **SurfaceGuis stay on the Parts.** Every text face (the course board, the post's screen, GERALD's plate, the
  newspaper's reader side) keeps its Parts host, made invisible (`meshHost` / `hide = true`). SurfaceGuis draw on a
  Transparency 1 part (RSS_Sign and batch 17 rely on this). Each mesh face sits **0.01 behind** that Gui plane.
- **Physics.** Every mesh part is inert (no collide / query / touch) and welded massless, or anchored under an
  anchored host. The Parts keep their names, prompts, collisions and tests.
- **Tris** are counted after the bevel; every model is under 5k.

## 1. The models

### 1. LOBSTER LUNCH's waiter: `WST_Waistcoat` (3580 tris)
- **Replaces:** `STN_Waistcoat` and `STN_BowTie` in `dressWaiter` (Stunts.luau:1363, :1367).
- **Preview:** `assets/preview/WST_Waistcoat.png`, `_onbody.png`, `_back.png`. **FBX:** `assets/export/WST_Waistcoat.fbx`.
- **Frame:** the UpperTorso's centre, authored on the 2 × 1.6 × 1 block torso. The code scales it by
  `(s.X / 2, s.Y / 1.6, s.Z / 1)` for the torso it is on.
- **Size:** 2.12 × 1.75 × 1.24. It is a shell 0.03 thick, 0.03–0.06 off the torso. The V opens to the white shirt
  from the bow tie down to y −0.18. The pointed front hem drops to −0.93, and the shoulders have a yoke over the top.
- **Parts:**

  | Part | Colour (PropColors) | Material | Notes |
  |---|---|---|---|
  | `WST_Vest` | 32,35,42 (CLR.darker) | Fabric | **REF**, centre **(0, −0.053, −0.0195)**. Fronts, shoulders, 3 welts |
  | `WST_Back` | 38,50,74 (CLR.navy) | SmoothPlastic 0.05 | the satin back with a half-belt |
  | `WST_Buttons` | 180,141,69 (CLR.brass) | Metal 0.3 | 4 buttons, the back buckle |
  | `WST_BowTie` | 32,35,42 | Fabric | at (0, 0.672, −0.5975), where the Parts bow was |
  | `WST_Collar` | white | SmoothPlastic | two wing-collar points under the bow |

### 2. MONEY BELT's tape: `MBT_Band` (868 tris) and `MBT_BandSq` (676 tris)
- **Replaces:** the `BLT_Wrap` box in `_mummify` (StuntsFlex.luau:1064). There is one wrap per stack row, sized
  `(s.X + l + r + 0.02, th, s.Z + f + bk + 0.02)`.
- **Preview:** `assets/preview/MBT_Band.png`, `_ontorso.png` (over two rows of stacks), `assets/preview/MBT_BandSq.png`.
- **FBX:** `assets/export/MBT_Band.fbx`, `assets/export/MBT_BandSq.fbx`.
- **Frame:** the wrap's centre. It is a crinkled tape loop (the crinkles go inward only, so the outside stays on the
  box). A peeled, torn end hangs off the front near the +X corner.
  - `MBT_Band` is authored **2.0 × 0.12 × 1.0**, for a torso.
  - `MBT_BandSq` is authored **1.0 × 0.12 × 1.0**, for a limb.
  - The code scales each to its box: `scale = size / authored`.
- **Parts:**
  - `MBT_Band` / `MBT_BandSq`: the **REF**, centre (0, 0, 0), exactly the box.
  - `MBT_BandFlap` / `MBT_BandSqFlap`: the torn end. It is its own part so the REF's bounds stay the box.
  - All are 158,162,168 (TAPE), Fabric.

### 3. The newspaper: `NWP_Newspaper` (2912 tris)
- **Replaces:** `NWS_Page` and `NWS_Spine` in `_openPaper` (Interactables.luau:2649–2666).
- **Preview:** `assets/preview/NWP_Newspaper.png` (the outside), `_reader.png`. **FBX:** `assets/export/NWP_Newspaper.fbx`.
- **Frame:** the page's frame (2.2 × 1.6, centred). The client's SurfaceGui draws on the page's **Back** (+Z, the
  reader), 0.015 out. The mesh's reader face never comes past z +0.004, so the Gui (an opaque cream sheet) covers it.
- **Size:** 2.2 × 1.6 × 0.083. A broadsheet held open:
  - the leaves fall back 0.06 at the edges, with a centre crease and the free corners hanging a little;
  - page layers show at the edges.
- **The print** is one-sided ink quads, with no text:
  - **Outside:** a front page (masthead block, a two-deck headline, a framed chart of a line going down with an
    arrow, columns) and a back page of stock tables.
  - **Reader side:** faint column lines, for anyone standing behind the reader.
- **Parts:**
  - `NWP_Sheet` (cream 240,236,224): **REF**, centre **(0, 0, −0.0376)**.
  - `NWP_Edges` (204,198,182).
  - `NWP_Print` (ink 38,40,46).
  - All SmoothPlastic.

### 4. THE COURSE: `CRS_MeshTable` (1936), `CRS_MeshBoard` (1628), `CRS_MeshStool` (2272 tris)
- **Replaces:** in `buildCourse` (Stunts.luau:2775), `CRS_Table` / `CRS_TableLeg` (:2780–2783) and `CRS_BoardLeg` /
  `CRS_Board` (:2809–2810); in `_course`, `CRS_Stool` (:2861).
- **Kept as Parts:** the tent card, the cash and the batch 16 ring light.
- **Preview:** `assets/preview/CRS_MeshTable.png`, `_set.png` (the table, board and stools together),
  `CRS_MeshBoard.png`, `CRS_MeshStool.png`. **FBX:** `assets/export/CRS_MeshTable.fbx`, `CRS_MeshBoard.fbx`,
  `CRS_MeshStool.fbx`.
- **CRS_MeshTable** (course frame `o`, 3.48 × 2.48 × 1.68):
  - a cream cloth top, exactly the Parts top, so the cash still stands at y 2.48;
  - a pleated navy skirt on the front and both sides, with a cream band at its top;
  - steel folding legs, seen from the presenter's side.

  | Part | Colour | Material |
  |---|---|---|
  | `CRS_T_Top` | 236,232,220 | Fabric. **REF**, centre **(0, 2.4, 0)** |
  | `CRS_T_Skirt` | 16,28,50 | Fabric |
  | `CRS_T_Band` | 236,232,220 | Fabric |
  | `CRS_T_Legs` | 60,62,70 | Metal |

- **CRS_MeshBoard** (course frame, 2.4 × 4.48 × 0.76):
  - a navy face 2.2 × 1.4, front at z 0.37 (the Parts board's front and its Gui are at 0.36);
  - a thin brass frame;
  - a walnut A-frame easel: two front legs behind the board, a back leg to z 0.97, a ledge and a top clamp.

  | Part | Colour | Material |
  |---|---|---|
  | `CRS_B_Face` | 16,28,50 | SmoothPlastic. **REF**, centre **(−2.7, 3.3, 0.405)** |
  | `CRS_B_Frame` | 170,118,46 | Metal 0.2 |
  | `CRS_B_Easel` | 92,58,34 | Wood |

- **CRS_MeshStool** (stool frame = `stoolCF`, the floor; 0.9 × 0.9 × 0.9): a navy cushion with its top at 0.90 (the
  students sit there), a steel pan, four splayed chrome legs, a foot ring and feet.

  | Part | Colour | Material |
  |---|---|---|
  | `CRS_S_Seat` | 16,28,50 | Fabric. **REF**, centre **(0, 0.84, 0)** |
  | `CRS_S_Pan` | 60,62,70 | Metal |
  | `CRS_S_Legs` | chrome | Metal 0.3 |
  | `CRS_S_Feet` | 60,62,70 | SmoothPlastic |

### 5. THE JET SET's post: `JET_MeshPost` (3640 tris)
- **Replaces:** `JET_PostFoot`, `JET_PostLeg`, `JET_PostBody` and `JET_PostScreen` in `buildPost` (Stunts.luau:2211–2216).
- **Preview:** `assets/preview/JET_MeshPost.png`, `_scale.png` (a 5-stud body beside it), `_back.png`.
- **FBX:** `assets/export/JET_MeshPost.fbx`.
- **Frame:** the post's floor centre. The screen is toward −Z. Size 3.69 × 7.5 × 1.9.
  - The phone body is 3.6 × 6.4 × 0.32 (r 0.45), centred at y 4.3, as before.
  - The screen glass is 3.3 × 5.9 with its face at **z −0.18**, 0.01 behind the Parts screen's Gui at −0.19.
  - A camera pill sits in the top bezel (it is not behind the Gui text).
  - On the back: a camera island with three lenses and a flash. Side keys on both sides.
  - The stand: a weighted navy base, a steel pole, a cradle whose front lips hold only the bottom bezel, and a brace
    with a pad up the back.
- **Parts:**

  | Part | Colour | Material |
  |---|---|---|
  | `JET_P_Body` | 22,24,30 | SmoothPlastic 0.05. **REF**, centre **(0, 4.3, 0)** |
  | `JET_P_Screen` | 10,18,34 (the Parts screen) | SmoothPlastic |
  | `JET_P_Camera` | 8,9,12 (one colour: the pill, the island, lenses, flash) | SmoothPlastic 0.2 |
  | `JET_P_Keys` | 150,158,170 | Metal |
  | `JET_P_Stand` | 150,158,170 (its back pad too) | Metal |
  | `JET_P_Base` | 27,39,80 | SmoothPlastic |

### 6. THE RENTAL's ribbons: `COV_MeshRibbon` (340 tris)
- **Replaces:** `COV_Ribbon` and `COV_Ribbon2` (Stunts.luau:2507–2508). The batch 16 sheet and bow stay.
- **Preview:** `assets/preview/COV_MeshRibbon.png`, `_oncar.png` (twice, on the batch 16 cover).
- **FBX:** `assets/export/COV_MeshRibbon.fbx`.
- **Frame:** the unit cover's floor centre (batch 16's `COV_MeshSheet`). X and height are **unit**; the band is a
  real **0.6** wide in Z.
  - It follows the cover over the top (the rounded R 0.12 edge and the 0.02 sag) and down both X sides to 0.03
    above the floor.
  - It stands 0.006 (unit) off the cover, and more at the flared, waved hem.
  - Bounds: x ±0.52, y 0.03..1.008, z ±0.3. The importer pivots it on its authoring origin
    (`Vector3.new(0, -0.03, 0)` from the bottom-centre).
- **The cover's unit bounds are 1.0208 wide** (its hem flare), so `PropMesh.fit` scales the sheet by
  `(size.X + 0.4) / 1.0208`. The ribbon must use the same factor (§3.6).
- **Parts:** `COV_R_Band` (212,175,55, Foil): the REF and the only part. It is used twice; the second is turned 90°
  and made 0.4% bigger so the two do not z-fight where they cross.

### 7. The sprinkler head: `SPR_MeshHead` (2704 tris)
- **Replaces:** `SPR_Head`'s look (SetPieces.luau:4078). The Parts head stays: the test, the `SPR_Nozzle`
  attachment and the spray all use it.
- **Preview:** `assets/preview/SPR_MeshHead.png`, `_under.png`. **FBX:** `assets/export/SPR_MeshHead.fbx`.
- **Frame:** the ceiling point, hanging down. Size 0.55 × 0.335 × 0.55.
  - An escutcheon 0.55 across (as the Parts disc), then a brass nipple and hex.
  - The two-arm frame, with a red bulb between the arms.
  - A toothed deflector at y −0.335, just over the nozzle (−0.35).
- **Parts:**
  - `SPR_M_Plate` (176,182,190, Metal): **REF**, centre **(0, −0.0225, 0)**.
  - `SPR_M_Body` (180,141,69, Metal).
  - `SPR_M_Bulb` (205,50,45, Glass, Transparency 0.2).

### 8. The bathroom's hazard tape: `HZT_Tape` (44 tris)
- **Replaces:** the `BTH_TapeStripe` loop in the bathroom shut (SetPieces.luau:3618–3624).
- **Preview:** `assets/preview/HZT_Tape.png`, `_run.png`. **FBX:** `assets/export/HZT_Tape.fbx`.
- **Frame:** one **0.9** tile, centred: 0.9 × 0.16 × 0.012. Black 45° stripes (period 0.45) are on both faces,
  clipped at the tile ends, so tiles join seamlessly. The code tiles it jamb to jamb and stretches the tiles a
  little to fit.
- **Parts:**
  - `HZT_Band` (245,205,40, TAPE_YELLOW): **REF**, centre (0, 0, 0).
  - `HZT_Stripes` (32,35,42, INK).
  - Both SmoothPlastic.

### 9. GERALD's nameplate: `GNP_Nameplate` (796 tris)
- **Replaces:** the `FSH_Nameplate` slab in `_nameplate` (SetPieces.luau:2871). The Parts plate keeps its Gui and
  the Scenes test's size check.
- **Preview:** `assets/preview/GNP_Nameplate.png`, `_ondesk.png`. **FBX:** `assets/export/GNP_Nameplate.fbx`.
- **Frame:** the **plate's own frame**, tilt and all. It is authored at **w = 2.0** (h 0.64); the code scales it by
  `w / 2`.
  - The navy face's front is at z −0.03 (the plate's front and its Gui are at −0.04).
  - A thin brass bezel sits outside the text area.
  - A walnut wedge behind, standing on the desk (0.33 under the plate centre, along the world vertical), and a low
    walnut lip in front of the plate's foot. The lip is under the bottom 6%, where there is no text.
- **Size:** 2.08 × 0.74 × 0.43.
- **Parts:**

  | Part | Colour | Material |
  |---|---|---|
  | `GNP_Face` | 16,28,50 | SmoothPlastic. **REF**, centre **(0, 0, 0)** |
  | `GNP_Frame` | 170,118,46 | Metal 0.2 |
  | `GNP_Block` | 92,58,34 | Wood |

### 11. The cider's popped cap: `SDC_Cap` (1608 tris)
- **Replaces:** the `CHM_Cork` cylinder (Interactables.luau:3670). It is still the physics part that flies.
- **A soda cap, on purpose.** A cork-and-cage reads as champagne, and the brief says to fall back to a plain soda
  cap if it reads as alcohol at all. It is a ridged gold screw cap (the cider bottle's cap is FOIL gold), a white
  liner you see from below, and the snapped tamper ring hanging under it.
- **Preview:** `assets/preview/SDC_Cap.png`, `_pop.png`. **FBX:** `assets/export/SDC_Cap.fbx`.
- **Frame:** the cork's frame. Its axis is the cork's Y (the neck's up), opening down. Size 0.16 × 0.13 × 0.17.
- **Parts:**
  - `SDC_Cap` (212,175,55, SmoothPlastic): **REF**, centre (0, 0, 0).
  - `SDC_Liner` (236,236,230).
  - `SDC_Ring` (212,175,55).

### 12. THE EXECUTIVE PUTTER, right-handed: `GLF_Putter` (876 tris, unchanged)
- **The problem** (HANDOFF_2026-10-10 §21): the batch 18 putter was a left-hander's blade. Held toe-out by the
  measured right-handed Tool.Grip, its navy insert faced away from the target. So the code read the striking face
  off the back flange, by negating the marker's Z (Golf.luau:244).
- **The fix:** `golf_course.py` now mirrors the whole putter through the shaft's plane (Blender Y, i.e. Roblox Z;
  `RIGHT_HANDED = True` at the end of `putter()`), with the normals put right.
  - The grip, the shaft, the 70° lie, the sole, the toe (−X) and the hosel are unchanged.
  - Every part name is unchanged: PTR_Grip, PTR_GripBand, PTR_Shaft, PTR_Head, PTR_FaceInsert, PTR_HeadLine,
    PTR_Hand, PTR_HeadCentre.
  - The pivot (`PTR_Hand` at the origin) is unchanged.
- **Preview:** `assets/preview/GLF_Putter_head.png`, now shot from +Z (the face); `GLF_Putter.png` (from −Z, now the
  back flange); `GLF_Putter_scale.png`. The contact sheet has the before and after side by side.
- **FBX:** `assets/export/GLF_Putter.fbx`. It is in this bundle and replaces the batch 18 copy when imported.
- **Changed numbers** (Roblox, the model frame). Everything else is identical: x −1.590..0.174 and y −2.906..0.320
  overall, head centre (−1.240, −2.753, 0), PTR_Hand (0, 0, 0).

  | | batch 18 | batch 19 |
  |---|---|---|
  | The face / insert looks | −Z | **+Z** |
  | `PTR_FaceInsert` centre | (−1.240, −2.776, −0.113) | **(−1.240, −2.776, +0.113)** |
  | `PTR_HeadCentre` marker | (−1.240, −2.776, −0.110) | **(−1.240, −2.776, +0.110)** |
  | Back flange | z −0.01..+0.11 | **z −0.11..+0.01** |
  | Overall z | −0.120..+0.110 | **−0.110..+0.120** |

- **The code's attachment does not move.** Golf.luau negated the marker's Z, so it already put `PTR_HeadCentre` at
  **(−1.240, −2.776, +0.110)**. Read straight, the new marker gives the same point. So Tool.Grip, `PUTTER.STANCE_*`
  and the solved arms all stay valid.
- **The one code change (§3.12) is required with the import.** Without it, the old negation would put the
  attachment on the back of the new head.

## 2. Studio import (EDIT mode)

1. **Regenerate PropColors:** `python assets/propcolors.py`. This writes `src/shared/PropColors.luau` (the code
   lane's file); let Rojo sync it.
2. **Load the bundle** in the command bar (no Import 3D click):
   ```lua
   local m = game:GetService("InsertService"):LoadAsset(130269878483064)
   m.Name = "_BrokeStreet_Batch19"
   m.Parent = workspace
   ```
3. **Split it:** paste all of `assets/import_props.luau` into the command bar. Expect `14 props, 49 parts`,
   `MISSED 0`, and no UNCLAIMED:

   | Model | Parts | | Model | Parts |
   |---|---|---|---|---|
   | WST_Waistcoat | 5 | | JET_MeshPost | 6 |
   | MBT_Band | 2 | | COV_MeshRibbon | 1 |
   | MBT_BandSq | 2 | | SPR_MeshHead | 3 |
   | NWP_Newspaper | 3 | | HZT_Tape | 2 |
   | CRS_MeshTable | 4 | | GNP_Nameplate | 3 |
   | CRS_MeshBoard | 3 | | SDC_Cap | 3 |
   | CRS_MeshStool | 4 | | **GLF_Putter** (replaced) | 8 |

   PropLibrary grows by 13; GLF_Putter is replaced in place.
4. **Check:**
   - `#ServerStorage.PropLibrary.WST_Waistcoat:GetChildren() == 5` (and the rest).
   - `PropLibrary.GLF_Putter.PTR_HeadCentre.Position.Z` is **+0.110** relative to its pivot (it was −0.110).
   - `PropLibrary.COV_MeshRibbon:GetPivot().Position.Y` = the ribbon's lowest Y − 0.03.
   - `PropLibrary.SPR_MeshHead`'s pivot is the escutcheon's top.
5. **At the same moment, apply §3.12** (Golf.luau), so the putter's face point stays on the face.
6. **Save the place** (File > Save to Roblox). Imports live only until she saves. Put the Edit camera back if you
   captured anything.

## 3. Code changes (mesh first, Parts fallback)

Each snippet sits **after** the Parts are built and leaves them in place (invisible), so every name, prompt, Gui,
collision and test keeps working. If the template is missing, nothing changes. `PropMesh`, `meshHost` and
`meshMaterials` already exist in Stunts.luau (:158, :164, :172). `PropMesh` exists in StuntsFlex (:47) and
Interactables (:189). SetPieces requires it locally, the way `_peel` does (:2115).

### 3.1 The waiter (Stunts.luau `dressWaiter`, after `weld(torso, bow)` at :1369)
```lua
		-- Blender batch 19: the waistcoat mesh, scaled to this torso (authored on the
		-- 2 x 1.6 x 1 block torso, where WST_Vest's centre is (0, -0.053, -0.0195))
		if PropMesh then
			local sv = Vector3.new(s.X / 2, s.Y / 1.6, s.Z / 1)
			local ok, wm = pcall(PropMesh.attach, "WST_Waistcoat", torso,
				{ ref = "WST_Vest", scale = sv, at = CFrame.new(Vector3.new(0, -0.053, -0.0195) * sv) })
			if ok and wm then
				vest.Transparency = 1
				bow.Transparency = 1
				meshMaterials(wm, { { "WST_Vest", Enum.Material.Fabric }, { "WST_BowTie", Enum.Material.Fabric },
					{ "WST_Back", Enum.Material.SmoothPlastic, 0.05 }, { "WST_Buttons", Enum.Material.Metal, 0.3 } })
			end
		end
```

### 3.2 The Money Belt tape (StuntsFlex.luau `_mummify`, after `weldAt(p, w)` at :1066)
```lua
				-- Blender batch 19: the tape mesh over the box. MBT_Band is authored
				-- 2 x 0.12 x 1 (a torso), MBT_BandSq 1 x 0.12 x 1 (a limb).
				if PropMesh then
					local wide = size.X > size.Z * 1.4
					local nm = if wide then "MBT_Band" else "MBT_BandSq"
					local a = if wide then Vector3.new(2, 0.12, 1) else Vector3.new(1, 0.12, 1)
					local okT, tm = pcall(PropMesh.attach, nm, w, { ref = nm, scale = size / a })
					if okT and tm then
						w.Transparency = 1
						PropMesh.material(tm, Enum.Material.Fabric)
					end
				end
```
- The mesh is a child of the wrap, so `for _, w in ipairs(rec.wraps) do w:Destroy() end` (:1241) still clears it.
- The StuntsFlex test reads `rec.wraps`, which are still the Parts.

### 3.3 The newspaper (Interactables.luau `_openPaper`, after `w2.Parent = spine` at :2666)
```lua
	-- Blender batch 19: the broadsheet over the two slabs. NWS_Page keeps the
	-- reader's SurfaceGui (the client finds it by name); it draws on an invisible part.
	if PropMesh then
		local okN, nm = pcall(PropMesh.attach, "NWP_Newspaper", page, { ref = "NWP_Sheet", at = CFrame.new(0, 0, -0.0376) })
		if okN and nm then
			page.Transparency = 1
			spine.Transparency = 1
		end
	end
```

### 3.4 THE COURSE (Stunts.luau)
**`buildCourse`, before `m.WorldPivot = o` (:2828):**
```lua
	-- Blender batch 19: the skirted table and the easel board over the Parts
	local tableM = PropMesh and PropMesh.clone("CRS_MeshTable", "CRS_T_Top", Vector3.new(0, 2.4, 0))
	if tableM then
		tableM:PivotTo(o)
		meshMaterials(tableM, { { "CRS_T_Legs", Enum.Material.Metal }, { "CRS_T_", Enum.Material.Fabric } })
		tableM.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BasePart") and (d.Name == "CRS_Table" or d.Name == "CRS_TableLeg") then meshHost(d) end
		end
	end
	local boardM = PropMesh and PropMesh.clone("CRS_MeshBoard", "CRS_B_Face", Vector3.new(-2.7, 3.3, 0.405))
	if boardM then
		boardM:PivotTo(o)
		meshMaterials(boardM, { { "CRS_B_Easel", Enum.Material.Wood }, { "CRS_B_Frame", Enum.Material.Metal, 0.2 } })
		boardM.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			-- CRS_Board keeps its faceText SurfaceGui
			if d:IsA("BasePart") and (d.Name == "CRS_Board" or d.Name == "CRS_BoardLeg") then meshHost(d) end
		end
	end
```

**`_course`, after `stool.CFrame = ...` (:2863):**
```lua
			local stoolM = PropMesh and PropMesh.clone("CRS_MeshStool", "CRS_S_Seat", Vector3.new(0, 0.84, 0))
			if stoolM then
				stoolM:PivotTo(stoolCF)
				meshMaterials(stoolM, { { "CRS_S_Seat", Enum.Material.Fabric }, { "CRS_S_Legs", Enum.Material.Metal, 0.3 },
					{ "CRS_S_Pan", Enum.Material.Metal } })
				stoolM.Parent = course
				meshHost(stool)
			end
```
The students' seat height (y + 0.9) is unchanged: the cushion's top is 0.90.

### 3.5 The post (Stunts.luau `buildPost`, before `m.WorldPivot = o` at :2269)
```lua
	-- Blender batch 19: the phone and its stand over the Parts; JET_PostScreen
	-- keeps the SurfaceGui (the mesh glass is 0.01 behind it)
	local postM = PropMesh and PropMesh.clone("JET_MeshPost", "JET_P_Body", Vector3.new(0, 4.3, 0))
	if postM then
		postM:PivotTo(o)
		meshMaterials(postM, { { "JET_P_Body", Enum.Material.SmoothPlastic, 0.05 }, { "JET_P_Camera", Enum.Material.SmoothPlastic, 0.2 },
			{ "JET_P_Keys", Enum.Material.Metal }, { "JET_P_Stand", Enum.Material.Metal } })
		postM.Parent = m
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 8) == "JET_Post" then meshHost(d) end
		end
	end
```

### 3.6 The rental's ribbons (Stunts.luau, inside `if PropMesh then`, after the `bowM` block ends at :2532)
```lua
		-- Blender batch 19: the ribbons over the cover and down its sides. The unit
		-- cover is 1.0208 wide (its hem flare), so this matches PropMesh.fit's factor.
		local ribX = PropMesh.clone("COV_MeshRibbon")
		local ribZ = PropMesh.clone("COV_MeshRibbon")
		if ribX and ribZ then
			local h = size.Y + 0.25
			PropMesh.scale(ribX, Vector3.new((size.X + 0.4) / 1.0208, h, 1))
			ribX:PivotTo(spot)
			-- the second runs along Z, 0.4% bigger so the two never z-fight where they cross
			PropMesh.scale(ribZ, Vector3.new((size.Z + 0.4) / 1.0208 * 1.004, h * 1.004, 1))
			ribZ:PivotTo(spot * CFrame.Angles(0, math.pi / 2, 0))
			for _, r in ipairs({ ribX, ribZ }) do
				PropMesh.material(r, Enum.Material.Foil)
				r.Parent = cover
			end
			for _, d in ipairs(cover:GetChildren()) do
				if d.Name == "COV_Ribbon" or d.Name == "COV_Ribbon2" then meshHost(d) end
			end
		end
```
The cover is lifted and lowered with `cover:PivotTo` (:2534, :2614), so the ribbons go with it.

### 3.7 The sprinkler (SetPieces.luau `sprinkler`, after `head.Parent = self:_stageFolder()` at :4083)
```lua
	-- Blender batch 19: the sprinkler over the Parts disc (SPR_Head keeps the
	-- nozzle, the spray and the test's name)
	local okS, PM = pcall(function() return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	local sprM = okS and PM and PM.clone("SPR_MeshHead", "SPR_M_Plate", Vector3.new(0, -0.0225, 0))
	if sprM then
		sprM:PivotTo(CFrame.new(c.X, ceiling, c.Z))
		PM.material(sprM, Enum.Material.Metal)
		local bulb = sprM:FindFirstChild("SPR_M_Bulb", true)
		if bulb and bulb:IsA("BasePart") then
			bulb.Material = Enum.Material.Glass
			bulb.Transparency = 0.2
		end
		sprM.Parent = head
		head.Transparency = 1
	end
```

### 3.8 The hazard tape (SetPieces.luau, the bathroom shut: replace the loop at :3618–3624)
```lua
	local okH, PM = pcall(function() return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	if okH and PM and PM.has("HZT_Tape") then
		-- Blender batch 19: 0.9 tiles, stretched a little to meet the jambs
		-- (at least 8: the Bathroom test counts the tape's children)
		local n = math.max(8, math.ceil((x1 - x0) / 0.9))
		local len = (x1 - x0) / n
		for i = 0, n - 1 do
			local tile = PM.clone("HZT_Tape", "HZT_Band", Vector3.zero)
			if tile then
				PM.scale(tile, Vector3.new(len / 0.9, 1, 1))
				tile:PivotTo(CFrame.new(x0 + len * (i + 0.5), ty, coneZ))
				tile.Parent = tape
			end
		end
	else
		for i = 0, count - 1 do
			part({
				Name = "BTH_TapeStripe", Size = Vector3.new(seg, 0.16, 0.03),
				CFrame = CFrame.new(x0 + seg * (i + 0.5), ty, coneZ),
				Color = if i % 2 == 0 then TAPE_YELLOW else INK,
			}).Parent = tape
		end
	end
```
Today `x1 − x0 = 6.6`, so that is 8 tiles of 0.825. `Bathroom.luau:178` wants `#tape:GetChildren() >= 8`, and 8 tile Models pass it.

### 3.9 GERALD's nameplate (SetPieces.luau `_nameplate`, after `plate.Parent = bowl` at :2875)
```lua
	-- Blender batch 19: the walnut-and-brass desk plate, scaled to this plate
	-- (authored at w = 2); the Parts plate keeps the GERALD Gui and goes invisible
	local okP, PM = pcall(function() return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	if okP and PM then
		local okM, pm = pcall(PM.attach, "GNP_Nameplate", plate, { ref = "GNP_Face", scale = w / 2, hide = true })
		if okM and pm then
			PM.material(pm, Enum.Material.Wood, { "GNP_Face", "GNP_Frame" })
			local fr = pm:FindFirstChild("GNP_Frame", true)
			if fr and fr:IsA("BasePart") then
				fr.Material = Enum.Material.Metal
				fr.Reflectance = 0.2
			end
		end
	end
```
- The mesh is welded to the plate, so `_carry` (PivotTo, then the weld to the head) takes it along.
- **Check in Play:** the Scenes test's `t.geo.overlaps(bowl, nil, 0.03)` (Scenes.luau:610). The walnut block
  stands on the desk (0.33 under the plate centre) and reaches 0.16 behind and 0.10 in front of the plate. Mesh
  parts are CanQuery false, but if that helper reads bounding boxes and complains, lower its tolerance's scope to
  BaseParts that are not under `BSMesh` models.

### 3.10 The cider cap (Interactables.luau `_champagne`, after `cork.CFrame = ...` at :3674)
```lua
		-- Blender batch 19: the popped cap over the physics cylinder (a soda cap: no cork-and-cage)
		if PropMesh then
			pcall(PropMesh.attach, "SDC_Cap", cork, { ref = "SDC_Cap", hide = true })
		end
```
- The cap is welded massless, so the cork's flight, collisions and `CORK_LIFETIME` cleanup are unchanged.
- The CHAMPAGNE (Celebration Cider) bottle pops the same cap.

### 3.12 The putter (Golf.luau `_buildPutter`, :243–245): REQUIRED with the import
Replace
```lua
			headCentre = if mark then Vector3.new(mark.Position.X, mark.Position.Y, -mark.Position.Z)
				else Vector3.new(-1.24, -2.776, 0.11)
```
with
```lua
			-- the striking face is +Z: the batch 19 mesh is right-handed (its marker is
			-- at +0.110); abs() also keeps a batch 18 PropLibrary (marker -0.110) right
			headCentre = if mark then Vector3.new(mark.Position.X, mark.Position.Y, math.abs(mark.Position.Z))
				else Vector3.new(-1.24, -2.776, 0.11)
```
Update the comment at :239–240 to say the face is the insert's side (a right-hander's blade). Nothing else in
Golf.luau, GolfShot or GolfPoses reads the face's side:
- they read the `PTR_HeadCentre` attachment, whose position is unchanged;
- Tool.Grip (:294) and `PUTTER.STANCE_BACK` / `STANCE_ALONG` stay as measured.

## 4. Self-review notes

- **Reads at game scale:**
  - the waiter reads as a waiter (V to the white shirt, bow tie, brass buttons, satin back);
  - the tape reads as duct tape across the gap between the stack rows, with a torn end;
  - the paper reads as a broadsheet from behind (the chart going down is the joke);
  - the course reads as a seminar (skirted table, easel, stools);
  - the post reads as a phone on a selfie stand;
  - the ribbons cross like gift wrap;
  - the sprinkler is the real shape (red bulb, toothed deflector).
- **Weakest reads:**
  - the hazard tape is flat (no sag), because the cone heights are measured at run time;
  - the cap is tiny, so it reads as a gold blink in flight;
  - the tape's crinkles show only in raking light.
- **Gold stays rare:**
  - the waistcoat buttons, the board frame and the nameplate bezel are thin brass;
  - the ribbons and the cap are gold because their Parts were (the bow and the bottle's cap already are);
  - everything else is navy, off-white, walnut or steel.
- **Content:** nothing tobacco, alcohol, drug, weapon or gambling related. Screened before upload.
  - The cork is a soda screw cap on purpose.
  - The newspaper has no text and no real masthead.
  - No branding anywhere.
