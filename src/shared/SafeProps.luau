--!strict
--[[
	SafeProps — THE RESKIN (2026-10-11, docs/RESKIN_2026-10-11.md).

	The owner's account drew a Roblox moderation warning for an uploaded
	cigar icon: "Roblox does not permit illegal or regulated content in any
	form. This can include alcohol, drugs, tobacco products". Her call: same
	jokes, safe props. The cigar is a gold-foil CHOCOLATE cigar (it is
	chocolate), the champagne and every bottle is sparkling CIDER.

	PropColors is GENERATED (assets/propcolors.py from the Blender colour
	maps) and baked into the place at import, so it is not edited. This is
	the override, applied at runtime where each prop is built or placed:
	  * Interactables (the cigar / champagne / cider tools)
	  * Wardrobe (OWN_HUMIDOR, OWN_ICE_BUCKET, mesh and Parts)
	  * Stunts:_libProp (THE PARTY's BTL_Sparkler)
	  * SetPieces POOL PARTY (COO_Cooler's bottles)
	  * Stations (the boss's CGR_CigarBox / CHM_IceBucket, DRK_* on the map)
	The shop / CAREER card photos copy those templates, so they follow.

	Three ways in:
	  SafeProps.apply(root)          exact part names (SafeProps.Map) -> the
	                                 look. Returns how many parts changed.
	  SafeProps.cider(tool, label)   a bottle becomes cider: amber glass on
	                                 its biggest part, gold on the rest, the
	                                 label art cleared. Returns the body part.
	  SafeProps.reskinLoose(model)   an upload whose part names we have
	                                 never seen: by name pattern (cigar /
	                                 band / bottle). Returns (changed, names).

	Ids, part names and asset names are NOT changed (save data and every
	FindFirstChild depend on them); only colour / material / texture.
]]

local SafeProps = {}

-- the palette. Chocolate is milk-chocolate brown, a shade warmer and
-- lighter than the old tobacco so it reads as a sweet in the hand.
SafeProps.CHOCOLATE = Color3.fromRGB(92, 54, 32)
SafeProps.CHOCOLATE_DARK = Color3.fromRGB(62, 36, 22)
SafeProps.FOIL = Color3.fromRGB(212, 175, 55)
SafeProps.CIDER = Color3.fromRGB(214, 150, 48)
SafeProps.APPLE = Color3.fromRGB(118, 176, 58)
SafeProps.APPLE_RED = Color3.fromRGB(190, 46, 42)
SafeProps.SODA = Color3.fromRGB(205, 50, 45)   -- a fizzy drink in a plastic bottle

type Look = { color: Color3, material: Enum.Material?, reflectance: number?, transparency: number? }

local GLASS: Enum.Material = Enum.Material.Glass
local FOIL: Enum.Material = Enum.Material.Foil
local PLASTIC: Enum.Material = Enum.Material.SmoothPlastic

-- exact part names, as the Blender meshes and the Parts builders name them
SafeProps.Map = {
	-- the cigar (batch 11 mesh and the Parts fallback share these names).
	-- CGR_Ember keeps its name (the client hangs the sparkle off its Tip)
	-- but is no longer lit: it is the twist of gold foil at the end.
	CGR_Body = { color = SafeProps.CHOCOLATE, material = PLASTIC },
	CGR_Band = { color = SafeProps.FOIL, material = FOIL },
	CGR_BandLabel = { color = SafeProps.APPLE_RED, material = PLASTIC },
	CGR_Ember = { color = SafeProps.FOIL, material = FOIL },
	CGR_Ash = { color = SafeProps.CHOCOLATE_DARK, material = PLASTIC },   -- the bitten end
	-- the shelf humidor (WRD_ mesh): chocolates in a cigar box
	WRD_OWN_HUMIDOR_Cigars = { color = SafeProps.CHOCOLATE, material = PLASTIC },
	WRD_OWN_HUMIDOR_Bands = { color = SafeProps.FOIL, material = FOIL },
	-- the shelf ice bucket (WRD_ mesh): a cider bottle in the ice
	WRD_OWN_ICE_BUCKET_Bottle = { color = SafeProps.CIDER, material = GLASS, reflectance = 0.2 },
	WRD_OWN_ICE_BUCKET_Label = { color = SafeProps.APPLE, material = PLASTIC },
	-- THE PARTY's sparkler bottle: was a black liquor bottle
	BTL_Glass = { color = SafeProps.CIDER, material = GLASS, reflectance = 0.15 },
	BTL_Label = { color = SafeProps.APPLE, material = PLASTIC },
	-- the POOL PARTY cooler: green glass necks in ice read as beer; red
	-- fizzy-drink bottles do not
	COO_Bottles = { color = SafeProps.SODA, material = PLASTIC },
} :: { [string]: Look }

local function clearArt(p: Instance)
	for _, d in ipairs(p:GetChildren()) do
		if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then d:Destroy() end
	end
	if p:IsA("MeshPart") then pcall(function() (p :: any).TextureID = "" end) end
end

local function dress(p: BasePart, look: Look)
	clearArt(p)
	p.Color = look.color
	if look.material then p.Material = look.material end
	if look.reflectance then p.Reflectance = look.reflectance end
	if look.transparency then p.Transparency = look.transparency end
end

-- the cigar's lit-end extras: a warm PointLight, a Fire / Smoke / emitter.
-- Only under a CGR_ part: apply() also runs over Stunts' library props, and
-- a stunt's own authored Fire is not ours to put out.
local function snuff(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("Smoke") or d:IsA("Fire") or d:IsA("PointLight") or d:IsA("ParticleEmitter") then
			local p = d.Parent
			if p and string.find(p.Name, "CGR_", 1, true) then d:Destroy() end
		end
	end
end

function SafeProps.apply(root: Instance?): number
	if not root then return 0 end
	local n = 0
	local list = root:GetDescendants()
	table.insert(list, root)
	for _, d in ipairs(list) do
		if d:IsA("BasePart") then
			local look = SafeProps.Map[d.Name]
			if look then
				dress(d, look)
				n += 1
			end
		end
	end
	snuff(root)
	return n
end

--[[
	A bottle becomes cider: the biggest visible part is amber glass, every
	other visible part gold (cap, foil), label art cleared. The same recolour
	the Robux round's cider has used since 2026-10-07, shared now so the
	champagne and any DRK_ bottle on the map get it too. Returns the body.
]]
function SafeProps.cider(root: Instance): BasePart?
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("SurfaceGui") or d:IsA("Texture") then d:Destroy() end
	end
	local body: BasePart? = nil
	local vol = -1
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			if d:IsA("MeshPart") then pcall(function() (d :: any).TextureID = "" end) end
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > vol then body, vol = d, v end
		end
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			d.Color = if d == body then SafeProps.CIDER else SafeProps.FOIL
		end
	end
	if body then body.Material = GLASS end
	return body
end

-- name patterns for uploads we have never seen the inside of
local LOOSE: { { pat: string, look: Look } } = {
	{ pat = "cigar", look = { color = SafeProps.CHOCOLATE, material = PLASTIC } },
	{ pat = "tobacco", look = { color = SafeProps.CHOCOLATE, material = PLASTIC } },
	{ pat = "band", look = { color = SafeProps.FOIL, material = FOIL } },
	{ pat = "bottle", look = { color = SafeProps.CIDER, material = GLASS, reflectance = 0.15 } },
	{ pat = "wine", look = { color = SafeProps.CIDER, material = GLASS, reflectance = 0.15 } },
	{ pat = "champ", look = { color = SafeProps.CIDER, material = GLASS, reflectance = 0.15 } },
	{ pat = "label", look = { color = SafeProps.APPLE, material = PLASTIC } },
}

--[[
	An owner upload (CGR_CigarBox, CHM_IceBucket, DRK_*) by part-name
	pattern. Returns (parts changed, the names it saw) so the caller can
	print them: "0 changed" means it is one textured mesh and needs a Studio
	look or a new model (docs/RESKIN_2026-10-11.md).
]]
function SafeProps.reskinLoose(model: Instance): (number, { string })
	local n = 0
	local seen: { string } = {}
	local list = model:GetDescendants()
	table.insert(list, model)
	for _, d in ipairs(list) do
		if d:IsA("BasePart") then
			if #seen < 24 then table.insert(seen, d.Name) end
			local look = SafeProps.Map[d.Name]
			if not look then
				local name = string.lower(d.Name)
				for _, r in ipairs(LOOSE) do
					if string.find(name, r.pat, 1, true) then
						look = r.look
						break
					end
				end
			end
			if look then
				dress(d, look)
				n += 1
			end
		end
	end
	snuff(model)
	return n, seen
end

return SafeProps
