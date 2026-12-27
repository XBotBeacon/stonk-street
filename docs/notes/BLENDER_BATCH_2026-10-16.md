# Blender batch 17 (2026-10-16): the most visible placeholders

**What this is.** Eleven Blender meshes that replace the Parts placeholders at the top of
docs/notes/ASSET_AUDIT_2026-10-15.md ("Placeholders players can still see"). They are built,
self-reviewed and uploaded. They are **not** imported into Studio, and **no code is wired**.
This doc is the handoff for the Studio agent: §2 imports them, §3 switches the code.

- Script: `assets/blender/props/batch17.py`. Rebuild with
  `blender -b -P assets/blender/props/batch17.py [-- NAME ...]`.
- Bundle: `assets/export/Batch17/_BrokeStreet_Batch17.fbx`. It holds 11 props and 40 MeshParts,
  and is uploaded under the group as **asset 101159520751912** (recorded in `assets/uploaded.json`).
- Contact sheet: `docs/mockups/blender_batch_2026-10-16.png`.
- `assets/import_props.luau` is already extended: the new PROPS prefixes, the PIVOTS and
  `_BrokeStreet_Batch17` in IMPORT_NAMES.
- Nothing is live until both places are published, and the publish hold still applies.

## 1. The models

Every model has a **reference part** (REF). Its bounds centre is the imported MeshPart's
`Position`, and it lands on a known point of the frame the Parts builder uses. The code
places each model with `PropMesh.attach(name, host, { ref = REF, at = AT })` (or `clone`).
All REF and AT values below are in the **Roblox** frame and were measured from the build.

Tris are counted after the bevel. Every model is under 5k.

### 1. Suit front: `SUT_SuitFront` (the 4 tie suits) and `SUT_ZipFront` (the 2 zip suits)
- **Replaces:** the Shirt / Tie / Knot / Lapel / Zip / Collar blocks in `suitAccessory`
  (Wardrobe.luau:701, SUITS at :688).
- **Preview:** `assets/preview/SUT_SuitFront.png`, `_front.png`, `_onbody.png`;
  `assets/preview/SUT_ZipFront.png`, `_onbody.png`.
- **FBX:** `assets/export/SUT_SuitFront.fbx`, `assets/export/SUT_ZipFront.fbx`.
- **Frame:** NeckAttachment with an **identity** offset (see §3.0). The torso front is at
  z = -0.5 and its top at y = 0. The fronts run down to the hem (y = -1.56), so the jacket
  has no edge mid-chest.
- **SUT_SuitFront** (1866 tris, 1.60 x 1.59 x 0.21). Parts:
  - `SUT_Shirt` (REF, AT `(0, -0.44, -0.515)`), the shirt V.
  - `SUT_Collar`, the points and the stand over the top edge.
  - `SUT_Tie`, a knot and a creased blade.
  - `SUT_Lapels`, both fronts with notched lapels and a breast-pocket welt.
  - `SUT_Square`, the pocket square on the wearer's left.
  - `SUT_Buttons`, two buttons below the V.
- **SUT_ZipFront** (2300 tris, 1.30 x 1.57 x 0.26). Parts:
  - `SUT_ZipBody` (REF, AT `(0, -0.78, -0.506)`), the front panel.
  - `SUT_ZipTrim`, the stand collar, tape, slider and pull.
  - `SUT_ZipTeeth`, one sawtooth strip.
- **Colours (code, per SUITS row):**

  | Parts | Colour | Material |
  |---|---|---|
  | `_Lapels`, `_ZipBody` | `spec.cloth` | `spec.lapelMat or Fabric` (Foil gets Reflectance 0.25) |
  | `_Shirt`, `_Collar` | `spec.shirt` | SmoothPlastic |
  | `_Tie` | `spec.tie` | Fabric |
  | `_ZipTrim`, `_ZipTeeth` | `spec.tie` | SmoothPlastic |
  | `_Square` | `CLR.white` | SmoothPlastic |
  | `_Buttons` | `spec.cloth:Lerp(Color3.new(), 0.45)` | SmoothPlastic |

### 2. Suspenders: `SPD_Suspenders`
- **Replaces:** the Strap / Clip blocks in `WORN.SUSPENDERS` (Wardrobe.luau:608).
- **Preview:** `assets/preview/SPD_Suspenders.png`, `_front.png`, `_onbody.png`.
- **FBX:** `assets/export/SPD_Suspenders.fbx`.
- **Frame:** BodyFrontAttachment with an **identity** offset. The front face is at z = 0 and the
  top edge at y = 0.8.
- **Model:** 3976 tris, 0.98 x 1.54 x 0.39. The straps run up the chest and bend back over the
  shoulder edge onto the top face. Each has a brass slide with the doubled strap below it, and
  a bulldog clip on the waistband.
- **Parts:**
  - `SPD_Straps` (REF, AT `(0, 0.065, 0.127)`): `CLR.red`, Fabric.
  - `SPD_Brass`: `CLR.brass`, Metal, `shiny(p, 0.4)`.

### 3. Company Lanyard: `LAN_Lanyard`
- **Replaces:** the Strap / Clip / Card / Band blocks in `WORN.GROUP_LANYARD` (Wardrobe.luau:741).
- **Preview:** `assets/preview/LAN_Lanyard.png`, `_front.png`, `_onbody.png`.
- **FBX:** `assets/export/LAN_Lanyard.fbx`.
- **Frame:** NeckAttachment, identity, the same as now.
- **Model:** 2864 tris, 0.66 x 1.53 x 0.27. The mesh card's face sits 0.01 **behind** the
  invisible Parts `Card`, so its `Engraving` (name and rank) still draws in front.
- **Parts:**
  - `LAN_Card` (REF, AT `(0, -1.2, -0.5725)`): `CLR.white`, SmoothPlastic.
  - `LAN_Stripe`: `CLR.navy`, a thin band in the card's top 9%, clear of the Name text, which
    starts at 12%.
  - `LAN_Holder`: Glass, Transparency 0.55, colour 225,232,240.
  - `LAN_Clip`: `CLR.gold`, Metal 0.4. It is the only gold, and it is small.
  - `LAN_Strap`: `CLR.navy`, Fabric. It runs up the chest and tucks over the top edge.

### 4. Gold and Brass Nameplates: `NPL_Nameplate` (one mesh, recoloured)
- **Replaces:** the Plate / Base blocks in `nameplate()` (Wardrobe.luau:630; GOLD and BRASS at :662).
- **Preview:** `assets/preview/NPL_Nameplate.png`, `_onbody.png`.
- **FBX:** `assets/export/NPL_Nameplate.fbx`.
- **Frame:** the existing one. The plate centre is the handle origin (HatAttachment,
  `CFrame.new(0, -1.25, 0)`, unchanged).
- **Model:** 1760 tris, 2.83 x 0.68 x 0.44. A framed plate with two finials on a stepped foot,
  double-sided. `NPL_Face` stops 0.01 short of both SurfaceGui planes (z = ±0.08), so both
  Engravings draw in front of it.
- **Parts:**
  - `NPL_Face` (REF, AT `(0, 0, 0)`) and `NPL_Plate`: `metal` (`CLR.gold` or `CLR.brass`), Metal,
    `shiny(p, reflect)`.
  - `NPL_Base`: gold gets 20,20,22 SmoothPlastic; brass gets 93,46,28 Wood.

### 5. THE ICE: `ICE_Chain`
- **Replaces:** the 15 Stone cubes and the Pendant in `WORN.THE_ICE` (Wardrobe.luau:586).
- **Preview:** `assets/preview/ICE_Chain.png`, `_front.png`, `_onbody.png`.
- **FBX:** `assets/export/ICE_Chain.fbx`.
- **Frame:** NeckAttachment, identity, the same as now. The stones follow the Parts' U.
- **Model:** 4696 tris, 1.06 x 1.18 x 0.31. "The ice is acrylic", done straight-faced:
  - 11 oversized cut stones in gold cups, sizes slightly mismatched (±10%), on a tennis chain;
  - a gold rope chain from the end stones over the shoulders;
  - a chunky dollar-sign pendant set with stones, **one of them missing** (a dark empty socket).
- **Parts:**
  - `ICE_Pendant` (REF, AT `(0, -0.9, -0.585)`; 0.1 lower than the old Pendant so the bigger $
    clears the chain): `CLR.gold`, Metal 0.45.
  - `ICE_Chain`: `CLR.gold`, Metal 0.45.
  - `ICE_Stones`: `ICE` (222,236,255), Glass, Transparency 0.15, Reflectance 0.55. These are
    the Parts stone values.
  - `ICE_Socket`: 20,22,28 SmoothPlastic.

### 6. The bell stand: `BLS_Stand` + `BLS_Bell`
- **Replaces:** about 12 Parts in `MoneyMoments.buildStand` (MoneyMoments.luau:439).
  `tidyStand` is at :528.
- **Preview:** `assets/preview/BLS_Stand.png`, `assets/preview/BLS_Bell.png`, `_under.png`,
  `_onstand.png` (the two together).
- **FBX:** `assets/export/BLS_Stand.fbx`, `assets/export/BLS_Bell.fbx`.
- **Frame:** buildStand's D frame: floor centre, front -Z.
- **BLS_Stand** (3256 tris, 2.72 x 6.86 x 2.78). The navy plinth, then all the brass in one part:
  - a two-step top moulding and a kick skirt;
  - a frame round the plaque, with four rosettes. The Parts `BEL_Plaque` and its
    `BEL_Engraving` stay visible inside it;
  - the turned post with a collar and capital, and the finial;
  - the arm with a scroll bracket, and the hinge fork at its end.

  Parts:
  - `BLS_Plinth` (REF, AT identity on host `BEL_Plinth`, whose centre is D·(0, 0.6, 0)): NAVY,
    SmoothPlastic.
  - `BLS_Brass`: BRASS, Metal.
- **BLS_Bell** (2016 tris, 1.53 x 1.69 x 1.53). A real bell profile with a shoulder band,
  waist and flared lip; a yoke on a pin between the fork's cheeks; a clapper that peeks below
  the lip at rest. **It still swings:** it is welded/parented into `BEL_Swing` under `BEL_Hinge`,
  and the pin is centred on the hinge, so `swing:PivotTo(home * CFrame.Angles(θ, 0, 0))` rocks
  the mesh round the pin's axis (Roblox X).

  Parts:
  - `BLS_BellPin` (REF, AT identity on host `BEL_Hinge`): BRASS_DARK, Metal.
  - `BLS_BellBody`: BRASS, Metal.
  - `BLS_BellClapper`: BRASS_DARK, Metal.

### 7a. The Terrible Coffee mug: `TCM_Mug`
- **Replaces:** the MUG_Body / Coffee / Band / Handle Parts in `buildCup` (DeskPerks.luau:322).
- **Preview:** `assets/preview/TCM_Mug.png`.
- **FBX:** `assets/export/TCM_Mug.fbx`.
- **Model:** 1664 tris, 0.33 x 0.42 high (the stain is 0.38 across).
  - a diner mug with a navy band (not gold; gold stays rare) and the handle toward -Z, the side
    the code turns to the trader's right;
  - the coffee, one drip down the side, and a pale ring where it stood yesterday.
- **Parts:**
  - `TCM_Body` (REF, AT `(0, 0.21, 0)`, the Parts mug centre).
  - `TCM_Handle`.
  - `TCM_Band`.
  - `TCM_Coffee`: the coffee and the drip.
  - `TCM_Stain`.

  PropColors colours them; no code colours are needed.

### 7b. The prank balloon: `BLN_Balloon`
- **Replaces:** PRK_BalloonBody / PRK_BalloonKnot in `Pranks:_buildBalloon` (Pranks.luau:639).
- **Preview:** `assets/preview/BLN_Balloon.png`, `_side.png`.
- **FBX:** `assets/export/BLN_Balloon.fbx`.
- **Model:** 3424 tris, 2.32 x 2.48 x 0.76. A round foil balloon: a flat-faced pillow, pleats
  at the rim, a crimped seam, a neck and two curls of white ribbon. The faces look ±Z.
- **Parts:**
  - `BLN_Body` (REF, AT identity on host `PRK_BalloonBody`): GOLD, Foil, Reflectance 0.25.
  - `BLN_Seam`: GOLD_DEEP, Foil.
  - `BLN_Ribbon`: white.

### 7c. The banana peel: `PEL_Peel`
- **Replaces:** the BAN_Middle / Stem / Flap / Curl / Tip Parts in `SetPieces:_peel`
  (SetPieces.luau:2089).
- **Preview:** `assets/preview/PEL_Peel.png`.
- **FBX:** `assets/export/PEL_Peel.fbx`.
- **Model:** 3920 tris, 1.55 x 0.30 x 1.61, about 2 studs across like the Parts. Three cupped
  flaps, the ends curling up, pale inside, brown tips and spots, and a bent stem.
- **Parts:**
  - `PEL_Hub` (REF, AT `(0, 0.085, 0)`).
  - `PEL_Skin`: PEEL_YELLOW.
  - `PEL_Inside`.
  - `PEL_Tips`: PEEL_BROWN.

  PropColors colours them.

**Skipped from the audit list** (not asked for in this pass): the newspaper, the Course's table
and stools, the JET_Post, the car cover's ribbons, the sprinkler head, the hazard tape,
GERALD's plate, VERA's sign, the cider cork, the waiter, the Money Belt and the EZ crown.

## 2. Import into ServerStorage.PropLibrary (Studio, EDIT mode)

1. **Regenerate PropColors** so the new parts get their colours:
   `python assets/propcolors.py`. This writes `src/shared/PropColors.luau`, which is your lane.
   Let Rojo sync it.
2. **Load the bundle** (no Import 3D click). In the command bar:
   ```lua
   local m = game:GetService("InsertService"):LoadAsset(101159520751912)
   m.Name = "_BrokeStreet_Batch17"
   m.Parent = workspace
   ```
3. **Split it:** paste all of `assets/import_props.luau` into the command bar. It already knows the
   Batch17 prefixes. Expect 11 new PropLibrary models:

   | Model | Parts |
   |---|---|
   | SUT_SuitFront | 6 |
   | SUT_ZipFront | 3 |
   | SPD_Suspenders | 2 |
   | LAN_Lanyard | 5 |
   | NPL_Nameplate | 3 |
   | ICE_Chain | 4 |
   | BLS_Stand | 2 |
   | BLS_Bell | 3 |
   | TCM_Mug | 5 |
   | BLN_Balloon | 3 |
   | PEL_Peel | 4 |

   That is 40 parts. Expect "MISSED 0" and no UNCLAIMED.

   If other `_BrokeStreet_*` bundles are still in Workspace, the script re-splits those too;
   that is harmless.
4. Check that `#ServerStorage.PropLibrary.SUT_SuitFront:GetChildren() == 6` (and the rest),
   then **save the place**. Imports live only until she saves.
5. Put the Edit camera back if you captured anything: `CFrame.lookAt((0,18,34),(0,3,0))`.

## 3. Code changes (mesh first, Parts fallback)

### 3.0 One fact to know first: the attachment offsets

Roblox welds an accessory as `Handle.CFrame = bodyAttachment.WorldCFrame *
accessoryAttachment.CFrame:Inverse()`. Under that rule two of the current Parts builders sit
in the wrong place:
- the suit piece (`CFrame.new(0, -0.34, -0.26)`) sits 0.34 **above** and 0.26 **behind** the
  neck point;
- the suspenders (`(0, 0, -0.08)`) sit 0.08 **inside** the torso front.

THE_ICE and the lanyard use identity, which is unambiguous. So the suit and suspender meshes
are authored for an **identity** offset on their body attachment, and the mesh path sets the
attachment's CFrame to identity. Nobody has measured the old offsets on a body
(docs/notes/ISSUES.md:1455 asks for exactly that). Verify with the probe in §3.7.

### 3.1 Wardrobe.luau: one helper, after `onHandle` (~:340)

```lua
--[[
	Blender batch 17 (2026-10-16): a mesh skin on a worn accessory. The
	PropLibrary copy is placed with its `ref` part at `at` in the handle's
	frame, then its parts are moved into the accessory and welded with a
	BS_Fix Weld in the part (the wristWatch way: AddAccessory clears joints
	on the Handle). The Parts stay (names, SurfaceGuis, tests) but go
	invisible. nil = no mesh: the Parts are worn, as before.
]]
local function skinWorn(acc: Accessory, h: BasePart, meshName: string, ref: string, at: CFrame): { [string]: BasePart }?
	if not PropMesh then return nil end
	local ok, m = pcall(PropMesh.attach, meshName, h, { ref = ref, at = at })
	if not (ok and m) then return nil end
	local out: { [string]: BasePart } = {}
	for _, p in ipairs(PropMesh.parts(m)) do
		local old = p:FindFirstChild("BS_MeshWeld")
		if old then old:Destroy() end
		p.Anchored = false
		p.Massless = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = false
		local w = Instance.new("Weld")
		w.Name = "BS_Fix"
		w.Part0 = h
		w.Part1 = p
		w.C0 = h.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
		p.Parent = acc
		out[p.Name] = p
	end
	m:Destroy()
	for _, d in ipairs(acc:GetChildren()) do
		if d:IsA("BasePart") and d.Name ~= "Handle" and not out[d.Name] then
			d.Transparency = 1
			d.CastShadow = false
		end
	end
	acc:SetAttribute("BSMesh", meshName)
	return out
end

local function dress(p: BasePart?, colour: Color3, mat: Enum.Material, reflect: number?)
	if not p then return end
	p.Color = colour
	p.Material = mat
	p.Reflectance = reflect or 0
end
```

### 3.2 THE_ICE (Wardrobe.luau:586): at the end, before `return acc`

```lua
	local m = skinWorn(acc, h, "ICE_Chain", "ICE_Pendant", CFrame.new(0, -0.9, -0.585))
	if m then
		dress(m.ICE_Chain, CLR.gold, Enum.Material.Metal, 0.45)
		dress(m.ICE_Pendant, CLR.gold, Enum.Material.Metal, 0.45)
		dress(m.ICE_Stones, ICE, Enum.Material.Glass, 0.55)
		if m.ICE_Stones then m.ICE_Stones.Transparency = 0.15 end
		dress(m.ICE_Socket, Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic)
	end
```

The Stunts test reads `ice.Pendant` (the hidden Parts pendant). Its position is unchanged.

### 3.3 SUSPENDERS (Wardrobe.luau:608): before `return acc`

```lua
	local m = skinWorn(acc, h, "SPD_Suspenders", "SPD_Straps", CFrame.new(0, 0.065, 0.127))
	if m then
		h:FindFirstChildWhichIsA("Attachment").CFrame = CFrame.new()   -- authored for identity (3.0)
		-- the BS_Fix C0s are handle-relative, so they need no change
		dress(m.SPD_Straps, CLR.red, Enum.Material.Fabric)
		dress(m.SPD_Brass, CLR.brass, Enum.Material.Metal, 0.4)
	end
```

### 3.4 Nameplates (Wardrobe.luau:630 `nameplate`): after the SurfaceGui loop, before `return acc, plate`

```lua
	local m = skinWorn(acc, h, "NPL_Nameplate", "NPL_Face", CFrame.new())
	if m then
		dress(m.NPL_Face, metal, Enum.Material.Metal, reflect)
		dress(m.NPL_Plate, metal, Enum.Material.Metal, reflect)
		if id == "NAMEPLATE_BRASS" then
			dress(m.NPL_Base, Color3.fromRGB(93, 46, 28), Enum.Material.Wood)
		else
			dress(m.NPL_Base, Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
		end
	end
```

`_applyWorn` still finds `acc.Plate` and its Engravings (now on an invisible plate, drawn in
front of `NPL_Face`). SurfaceGuis draw on a Transparency 1 part; RSS_Sign already relies on this.

### 3.5 Suits (Wardrobe.luau:701 `suitAccessory`): before `return acc`

```lua
	local m = if spec.zip
		then skinWorn(acc, h, "SUT_ZipFront", "SUT_ZipBody", CFrame.new(0, -0.78, -0.506))
		else skinWorn(acc, h, "SUT_SuitFront", "SUT_Shirt", CFrame.new(0, -0.44, -0.515))
	if m then
		h:FindFirstChildWhichIsA("Attachment").CFrame = CFrame.new()   -- authored for identity (3.0)
		local mat = spec.lapelMat or Enum.Material.Fabric
		local r = if mat == Enum.Material.Foil then 0.25 else 0
		dress(m.SUT_Lapels, spec.cloth, mat, r)
		dress(m.SUT_ZipBody, spec.cloth, mat, r)
		dress(m.SUT_Shirt, spec.shirt, Enum.Material.SmoothPlastic)
		dress(m.SUT_Collar, spec.shirt, Enum.Material.SmoothPlastic)
		dress(m.SUT_Tie, spec.tie, Enum.Material.Fabric)
		dress(m.SUT_ZipTrim, spec.tie, Enum.Material.SmoothPlastic)
		dress(m.SUT_ZipTeeth, spec.tie, Enum.Material.SmoothPlastic)
		dress(m.SUT_Square, CLR.white, Enum.Material.SmoothPlastic)
		dress(m.SUT_Buttons, spec.cloth:Lerp(Color3.new(), 0.45), Enum.Material.SmoothPlastic)
	end
```

Optional: StuntsFlex's gold lapels (StuntsFlex.luau:329) could use `SUT_SuitFront` the same way
in place of the older `LAP_Lapels`, with cloth SUIT_GOLD Foil, a white shirt and a black tie.

### 3.6 Company Lanyard (Wardrobe.luau:741): after the SurfaceGui loop, before `return acc`

```lua
	local m = skinWorn(acc, h, "LAN_Lanyard", "LAN_Card", CFrame.new(0, -1.2, -0.5725))
	if m then
		dress(m.LAN_Strap, CLR.navy, Enum.Material.Fabric)
		dress(m.LAN_Clip, CLR.gold, Enum.Material.Metal, 0.4)
		dress(m.LAN_Card, CLR.white, Enum.Material.SmoothPlastic)
		dress(m.LAN_Stripe, CLR.navy, Enum.Material.SmoothPlastic)
		dress(m.LAN_Holder, Color3.fromRGB(225, 232, 240), Enum.Material.Glass)
		if m.LAN_Holder then m.LAN_Holder.Transparency = 0.55 end
	end
```

The `Card` Part (invisible) keeps the `Engraving`; the Retention test reads it.

### 3.7 Probe: run once in Play after 3.1–3.6

```lua
local char = game.Players:GetPlayers()[1].Character
local ut = char:FindFirstChild("UpperTorso")
for _, n in ipairs({ "SUT_Shirt", "SUT_ZipBody", "SPD_Straps", "LAN_Card", "ICE_Pendant" }) do
	local p = char:FindFirstChild(n, true)
	if p then print(n, ut.CFrame:PointToObjectSpace(p.Position)) end
end
```

Expected on the R15 block body (NeckAttachment (0, 0.8, 0), BodyFront (0, 0, -0.5)):

| Part | Position in UpperTorso space |
|---|---|
| SUT_Shirt | (0, 0.36, -0.515) |
| SUT_ZipBody | (0, 0.02, -0.506) |
| SPD_Straps | (0, 0.065, -0.373) |
| LAN_Card | (0, -0.40, -0.573) |
| ICE_Pendant | (0, -0.10, -0.585) |

Z just in front of -0.5 means the piece sits on the chest. Also look at it in an Edit capture
on a rebuilt rig (stonk-street-looking-at-3d). The `_onbody` previews show the intended fit.

### 3.8 The bell stand (MoneyMoments.luau)

Require PropMesh at the top, the DeskPerks way (DeskPerks.luau:52):
```lua
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
```

Then skin it in `tidyStand` (:528). That function runs on a built stand and on one already in
the place, and it is idempotent:
```lua
	-- Blender batch 17: the brass-and-navy stand and a real bell over the Parts
	if PropMesh and not m:GetAttribute("BSMesh") then
		local plinth = m:FindFirstChild("BEL_Plinth")
		local hinge = swing and swing:FindFirstChild("BEL_Hinge")
		if plinth and hinge then
			local stand = PropMesh.attach("BLS_Stand", plinth, { ref = "BLS_Plinth", anchored = true })
			local bell = stand and PropMesh.attach("BLS_Bell", hinge, { ref = "BLS_BellPin", anchored = true })
			if bell then
				for _, p in ipairs(m:GetDescendants()) do
					if p:IsA("BasePart") and p.Name:sub(1, 4) == "BEL_" and p.Name ~= "BEL_Plaque" then
						p.Transparency = 1   -- still solid where SOLID says so
						p.CastShadow = false
					end
				end
				for _, p in ipairs(PropMesh.parts(stand)) do
					p.Material = if p.Name == "BLS_Plinth" then Enum.Material.SmoothPlastic else Enum.Material.Metal
					p.Color = if p.Name == "BLS_Plinth" then NAVY else BRASS
				end
				for _, p in ipairs(PropMesh.parts(bell)) do
					p.Material = Enum.Material.Metal
					p.Color = if p.Name == "BLS_BellBody" then BRASS else BRASS_DARK
				end
				m:SetAttribute("BSMesh", "BLS_Stand")
			elseif stand then
				stand:Destroy()
			end
		end
	end
```

How it behaves:
- `anchored = true` parents each copy under its host.
- The bell copy lives inside `BEL_Swing`, so the ring's `swing:PivotTo(...)` rocks it about the
  pin.
- Mesh parts are inert (no collide), so `SOLID` collision and the `BSBellPrompt` on `BEL_Plinth`
  are unchanged.

### 3.9 The Terrible Coffee mug (DeskPerks.luau:322 `buildCup`): before `m.Parent = folder()`

```lua
	if PropMesh then
		-- the mesh's frame is `at` (upright, handle -Z); the Parts body is at * up
		local ok, mesh = pcall(PropMesh.attach, "TCM_Mug", mug, { ref = "TCM_Body", at = up:Inverse(), anchored = true })
		if ok and mesh then
			for _, p in ipairs(m:GetChildren()) do
				if p:IsA("BasePart") then p.Transparency = 1 end
			end
		end
	end
```

### 3.10 The balloon (Pranks.luau:639 `_buildBalloon`)

Require PropMesh as in 3.8. Then, after the knot's weld:
```lua
	if PropMesh then
		local ok, mesh = pcall(PropMesh.attach, "BLN_Balloon", ball, { ref = "BLN_Body", scale = size / 2.4 })
		if ok and mesh then
			ball.Transparency = 1
			knot.Transparency = 1
			for _, p in ipairs(PropMesh.parts(mesh)) do
				p.Material = Enum.Material.Foil
				p.Reflectance = if p.Name == "BLN_Ribbon" then 0 else 0.25
			end
		end
	end
```
- The mesh is welded and massless, so `ball:GetMass()` (the lift) and the rope are unchanged.
- The disc can yaw on the rope, which a foil balloon does.
- If it tumbles, add an AlignOrientation (PrimaryAxisOnly, up), but test first.

### 3.11 The banana peel (SetPieces.luau:2089 `_peel`): before `model.WorldPivot = base`

```lua
	local okP, PropMesh = pcall(function() return require(Shared:WaitForChild("PropMesh", 2) :: ModuleScript) end)
	local mesh = okP and PropMesh and PropMesh.clone("PEL_Peel", "PEL_Hub", Vector3.new(0, 0.085, 0))
	if mesh then
		for _, p in ipairs(model:GetChildren()) do
			if p:IsA("BasePart") then p.Transparency = 1 end
		end
		mesh:PivotTo(base)
		mesh.Parent = model
	end
```
- The BAN_ Parts stay, invisible, so `stageNamed("BAN_Peel")` and `_watchPeel` (pivot-based)
  are unchanged.
- The Parts flaps got a random jitter. The mesh has fixed angles, but `yaw` already varies per
  peel.

## 4. Self-review notes
- **Reads at game scale (the `_onbody` / `_onstand` views):**
  - the suit reads as a jacket (shirt V, tie, pocket square, two buttons);
  - the suspenders read as braces with brass;
  - the lanyard card is a clean white tag for the Engraving;
  - the $ pendant and its missing stone read at body scale;
  - the bell hangs in the fork.
- **Weakest read:**
  - the mug's floor stain looks like a cord from low angles (fine from standing height);
  - the balloon's pleats show mainly in raking light.
- **Gold stays rare:**
  - the mug band is navy;
  - the lanyard has one small clasp;
  - the nameplate and THE ICE are gold by definition.
- **Content:** nothing tobacco, alcohol, drug, weapon or gambling related. Screened before
  upload. The pendant is a currency sign.
