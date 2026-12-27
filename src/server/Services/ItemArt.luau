--!nonstrict
--[[
	ItemArt (server) — OCT6 ITEM ART (2026-10-07).

	The shop and CAREER cards photograph each item's real 3D model in a
	ViewportFrame (client/UI/ItemArt.luau). The client cannot see
	ServerStorage, where every model lives, so this copies ONLY the models
	the cards need into ReplicatedStorage.BS_ItemArt, one Model per item id,
	at boot:

	  * the Wardrobe's templates (ServerStorage.BS_Wardrobe): desk / shelf /
	    floor props as they stand on the desk, worn pieces (shades, watch,
	    nameplates, lapels...) lifted off their Accessory. A suit's lapel
	    piece gets a plain torso block in the suit's cloth behind it, so the
	    card reads as a jacket on a tailor's dummy, not a floating tie.
	  * Interactables' tool templates (ServerStorage.BrokeStreet_Tools): the
	    money gun, cigar, champagne, cheque, brick phone.
	  * Config.ITEM_ART_MODEL[id] = { "Name", ... }: the first of those
	    names found in ServerStorage.PropLibrary / Props_Drinks / SetPieces
	    (stunts, Robux products, the desk-shop extras, the CAREER cash).
	    SetPieces rigs are built by NpcFactory a little after boot, so a
	    name not found at once is retried for up to RETRY_FOR seconds.

	Skipped on purpose: anything with an uploaded image in Config.ITEM_ART
	and any Marketplace item (`asset`): the client draws those from the
	image / rbxthumb and needs no model.

	Every copy is inert: scripts, sounds, prompts, click detectors, effects,
	guis, joints and constraints stripped; parts anchored, no collision /
	query / touch. Guarded: anything that fails is a card that keeps its
	drawn stand-in, never a boot error.

	Wiring (Main): ItemArt.publish({ wardrobe = wardrobe, interactables = interactables })
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ItemArt = {}

ItemArt.FOLDER = "BS_ItemArt"
local LIBRARIES = { "PropLibrary", "Props_Drinks", "SetPieces" }
local RETRY_FOR = 90   -- seconds to keep looking for a SetPieces rig
local STRIP = { "BaseScript", "Sound", "ProximityPrompt", "ClickDetector", "ParticleEmitter", "Beam",
	"Trail", "Fire", "Smoke", "Sparkles", "Light", "LayerCollector", "JointInstance", "Constraint",
	"WeldConstraint", "BodyMover", "Humanoid", "AnimationController", "ForceField", "Attachment",
	"Highlight", "Explosion", "Dialog", "TouchTransmitter" }

--[[
	Put a rig's parts where its joints say, BEFORE the joints are stripped.

	A rig template that has never been in the workspace has never been
	solved: its Motor6Ds hold the pose but every part still sits wherever it
	was made. Stripping the joints froze that, and THE ENTOURAGE's card
	(SetPieces.NPC_Bodyguard) photographed a body 860 studs wide — the card-art
	audit, 2026-10-10; that rig is jointed with AnimationConstraints, not
	Motor6Ds. So: walk the joints out from the root (either kind, either
	direction), then hang each accessory's
	Handle on the body attachment of the same name, then walk again for
	anything welded to a handle.
]]
local function assemble(m: Model)
	local root = (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart) :: BasePart?
	if not (root and root:IsA("BasePart")) then return end
	-- every joint as (part0, part1, offset from part0 to part1). Motor6D /
	-- Weld: C0 * C1:Inverse(). The newer AnimationConstraint rigs (and a
	-- RigidConstraint) join two attachments: att0.CFrame * att1.CFrame:Inverse().
	local joints: { { any } } = {}
	for _, j in ipairs(m:GetDescendants()) do
		if j:IsA("JointInstance") and j.Part0 and j.Part1 then
			table.insert(joints, { j.Part0, j.Part1, j.C0 * j.C1:Inverse() })
		elseif (j:IsA("AnimationConstraint") or j:IsA("RigidConstraint")) and j.Attachment0 and j.Attachment1 then
			local a0, a1 = j.Attachment0 :: Attachment, j.Attachment1 :: Attachment
			local p0, p1 = a0.Parent, a1.Parent
			if p0 and p0:IsA("BasePart") and p1 and p1:IsA("BasePart") then
				table.insert(joints, { p0, p1, a0.CFrame * a1.CFrame:Inverse() })
			end
		end
	end
	local placed = { [root] = true }
	local function walk()
		local moved = true
		while moved do
			moved = false
			for _, j in ipairs(joints) do
				local p0, p1, off = j[1] :: BasePart, j[2] :: BasePart, j[3] :: CFrame
				if placed[p0] and not placed[p1] then
					p1.CFrame = p0.CFrame * off
					placed[p1], moved = true, true
				elseif placed[p1] and not placed[p0] then
					p0.CFrame = p1.CFrame * off:Inverse()
					placed[p0], moved = true, true
				end
			end
		end
	end
	walk()
	-- accessories: by attachment name, onto a placed body part
	local bodyAtt: { [string]: Attachment } = {}
	for p in pairs(placed) do
		for _, a in ipairs(p:GetChildren()) do
			if a:IsA("Attachment") and not bodyAtt[a.Name] then bodyAtt[a.Name] = a end
		end
	end
	for _, acc in ipairs(m:GetDescendants()) do
		if acc:IsA("Accessory") then
			local h = acc:FindFirstChild("Handle")
			if h and h:IsA("BasePart") and not placed[h] then
				for _, a in ipairs(h:GetChildren()) do
					local target = a:IsA("Attachment") and bodyAtt[a.Name]
					if target then
						h.CFrame = target.WorldCFrame * a.CFrame:Inverse()
						placed[h] = true
						break
					end
				end
			end
		end
	end
	walk()
end

-- an inert Model copy of any template (Tool, Accessory, Model, BasePart)
local function inertModel(src: Instance, id: string, from: string): Model?
	local ok, c = pcall(function() return src:Clone() end)
	if not ok or not c then return nil end
	local m: Model
	if c:IsA("Model") and not c:IsA("Tool") then
		m = c
	else
		m = Instance.new("Model")
		if c:IsA("BasePart") then
			c.Parent = m
		else
			for _, ch in ipairs(c:GetChildren()) do ch.Parent = m end
			c:Destroy()
		end
	end
	if m:FindFirstChildWhichIsA("Humanoid", true) then
		pcall(assemble, m)   -- a rig: pose it from its joints first
	end
	for _, d in ipairs(m:GetDescendants()) do
		local kill = false
		for _, cls in ipairs(STRIP) do
			if d:IsA(cls) then kill = true break end
		end
		if kill and not d:IsA("Accessory") then
			d:Destroy()
		end
	end
	-- a Humanoid-less rig still draws; an Accessory inside a rig keeps its
	-- Handle where the build left it
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m.Name = id
	m:SetAttribute("BSArtFrom", from)
	return m
end

-- the suit's cloth behind its lapel piece (Wardrobe.SUITS[id].cloth)
local function dressDummy(m: Model, cloth: Color3)
	local shirt = m:FindFirstChild("Shirt", true) or m:FindFirstChild("Lapel", true)
	if not (shirt and shirt:IsA("BasePart")) then return end
	local at = shirt.CFrame
	local function block(name: string, size: Vector3, off: CFrame)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = cloth
		p.Material = Enum.Material.Fabric
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = at * off
		p.Parent = m
	end
	-- front is -Z (the tie sits in front of the shirt); the torso's front
	-- face is flush with the lapels' back
	block("ArtTorso", Vector3.new(1.9, 1.5, 0.6), CFrame.new(0, -0.18, 0.37))
	block("ArtArmL", Vector3.new(0.5, 1.5, 0.55), CFrame.new(-1.22, -0.2, 0.37))
	block("ArtArmR", Vector3.new(0.5, 1.5, 0.55), CFrame.new(1.22, -0.2, 0.37))
end

--[[
	V8 (2026-10-09): a suit's card photo is the suit ON A HANGER (Blender
	WRD_SUIT_DISPLAY, or WRD_SUIT_DISPLAY_ZIP for the tracksuit / pyjamas),
	recoloured from Wardrobe.SUITS. The owner: the chest-piece photo read as
	"a red box". No mesh in the libraries yet: nil, and the old dummy stays.
]]
local function suitDisplay(id: string, spec: any, find: (string) -> Instance?): Model?
	local src = find(if spec.zip then "WRD_SUIT_DISPLAY_ZIP" else "WRD_SUIT_DISPLAY")
		or find("WRD_SUIT_DISPLAY")
	if not src then return nil end
	local m = inertModel(src, id, "suit display")
	if not m then return nil end
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			local n = p.Name
			if string.find(n, "_Cloth", 1, true) then
				p.Color, p.Material = spec.cloth, Enum.Material.Fabric
			elseif string.find(n, "_Lapel", 1, true) then
				p.Color, p.Material = spec.cloth, spec.lapelMat or Enum.Material.Fabric
				if spec.lapelMat == Enum.Material.Foil then p.Reflectance = 0.25 end
			elseif string.find(n, "_Shirt", 1, true) then
				p.Color, p.Material = spec.shirt, Enum.Material.SmoothPlastic
			elseif string.find(n, "_Tie", 1, true) or string.find(n, "_Zip", 1, true) then
				p.Color, p.Material = spec.tie, Enum.Material.Fabric
			elseif string.find(n, "_Hanger", 1, true) then
				p.Color, p.Material = Color3.fromRGB(212, 175, 55), Enum.Material.Metal
				p.Reflectance = 0.3
			end
		end
	end
	return m
end

local function findInLibraries(name: string): Instance?
	for _, libName in ipairs(LIBRARIES) do
		local lib = ServerStorage:FindFirstChild(libName)
		local t = lib and lib:FindFirstChild(name)
		if t then return t end
	end
	return nil
end

-- every id a card can show: Cash cosmetics, pass suits, the lanyard
local function allItems(): { any }
	local out = table.clone(Config.COSMETICS or {})
	for _, it in ipairs((Config :: any).PASS_COSMETICS or {}) do table.insert(out, it) end
	local g = (Config :: any).GROUP_REWARD and (Config :: any).GROUP_REWARD.ITEM
	if g then table.insert(out, g) end
	return out
end

local function hasImage(id: string): boolean
	local img = ((Config :: any).ITEM_ART or {})[id]
	return typeof(img) == "string" and #img > 0
end

function ItemArt.publish(deps: { [string]: any })
	local folder = ReplicatedStorage:FindFirstChild(ItemArt.FOLDER)
	if folder then folder:Destroy() end
	folder = Instance.new("Folder")
	folder.Name = ItemArt.FOLDER
	folder.Parent = ReplicatedStorage

	local wardrobe = deps.wardrobe
	local interact = deps.interactables
	local suits: any = nil
	pcall(function()
		suits = (require(script.Parent:WaitForChild("Wardrobe")) :: any).SUITS
	end)

	local n, from = 0, {} :: { [string]: number }
	local function put(m: Model?, tag: string)
		if not m then return end
		m.Parent = folder
		n += 1
		from[tag] = (from[tag] or 0) + 1
	end

	-- 1. the Wardrobe and tool templates
	for _, item in ipairs(allItems()) do
		local id = tostring(item.id)
		if not hasImage(id) and not item.asset and not folder:FindFirstChild(id) then
			local ok, err = pcall(function()
				local prop = wardrobe and wardrobe.props and wardrobe.props[id]
				local worn = wardrobe and wardrobe.worn and wardrobe.worn[id]
				local tool = interact and interact.toolTemplates and interact.toolTemplates[id]
				if prop then
					put(inertModel(prop, id, "wardrobe prop"), "wardrobe")
				elseif worn and findInLibraries("WRD_" .. id .. "_DISPLAY") then
					-- V8: a worn piece with a Blender card model (shades on a
					-- stand, the watch, the nameplate) photographs that instead
					-- of the bits it bolts onto an avatar
					put(inertModel(findInLibraries("WRD_" .. id .. "_DISPLAY") :: Instance, id, "display"), "wardrobe")
				elseif worn then
					local spec = suits and suits[id]
					local shown = spec and typeof(spec.cloth) == "Color3" and suitDisplay(id, spec, findInLibraries)
					if shown then
						put(shown, "wardrobe")
					else
						local m = inertModel(worn, id, "wardrobe worn")
						if m and spec and typeof(spec.cloth) == "Color3" then dressDummy(m, spec.cloth) end
						put(m, "wardrobe")
					end
				elseif tool then
					put(inertModel(tool, id, "tool"), "tools")
				end
			end)
			if not ok then warn("[ItemArt] " .. id .. ": " .. tostring(err)) end
		end
	end

	-- every other tool template too (the cider A Round For The Floor pours
	-- is a tool but not a cosmetic; Config.ITEM_ART_ALIAS points at it)
	if interact and typeof(interact.toolTemplates) == "table" then
		for id, tool in pairs(interact.toolTemplates) do
			id = tostring(id)
			if not hasImage(id) and not folder:FindFirstChild(id) then
				pcall(function() put(inertModel(tool, id, "tool"), "tools") end)
			end
		end
	end

	-- MINI GOLF (2026-10-16): THE EXECUTIVE PUTTER (Services/Golf's template;
	-- not a cosmetic, so it is not in toolTemplates)
	local golf = interact and interact.golf
	if golf and golf.putter and not folder:FindFirstChild("GOLF_PUTTER") then
		pcall(function() put(inertModel(golf.putter, "GOLF_PUTTER", "tool"), "tools") end)
	end

	-- EXTRA LOADOUT SLOTS (2026-10-10): three of the suit-on-hanger photos the
	-- owner approved, side by side on a chrome rail — "three outfits" in one
	-- picture. (A Blender rail of three jackets was built first; she: "looks bad".)
	if suits and not hasImage("PASS_LOADOUT") and not folder:FindFirstChild("PASS_LOADOUT") then
		pcall(function()
			local m = Instance.new("Model")
			m.Name = "PASS_LOADOUT"
			m:SetAttribute("BSArtFrom", "three suit displays")
			-- overlapping like jackets on a real rail (side by side, three
			-- suits came out ~5 studs wide and tiny in a square card)
			local x, z = 0, 0
			for _, sid in ipairs({ "SUIT_NAVY", "SUIT_CREAM", "SUIT_VELVET" }) do
				local one = suits[sid] and suitDisplay(sid, suits[sid], findInLibraries)
				if one then
					-- bottom-centre of each display to (x, 0, 0), then step along
					local cf, size = one:GetBoundingBox()
					local at = cf.Position - Vector3.new(0, size.Y / 2, 0)
					for _, p in ipairs(one:GetDescendants()) do
						if p:IsA("BasePart") then p.CFrame = p.CFrame - at + Vector3.new(x, 0, z) end
					end
					x += size.X * 0.62
					z += 0.16
					for _, ch in ipairs(one:GetChildren()) do ch.Parent = m end
					one:Destroy()
				end
			end
			if x > 0 then
				-- a rail through the three hanger hooks (the top of the row)
				local cf, size = m:GetBoundingBox()
				local rail = Instance.new("Part")
				rail.Name = "Rail"
				rail.Shape = Enum.PartType.Cylinder
				rail.Size = Vector3.new(size.X + 0.3, 0.06, 0.06)
				rail.CFrame = CFrame.new(cf.Position.X, cf.Position.Y + size.Y / 2 - 0.04, cf.Position.Z)
				rail.Color = Color3.fromRGB(209, 213, 219)
				rail.Material = Enum.Material.Metal
				rail.Anchored, rail.CanCollide, rail.CanQuery, rail.CanTouch = true, false, false, false
				rail.Parent = m
				put(m, "wardrobe")
			else
				m:Destroy()
			end
		end)
	end

	-- 2. the named library models (Config.ITEM_ART_MODEL), retried for rigs
	local wanted: { [string]: { string } } = {}
	for id, names in pairs((Config :: any).ITEM_ART_MODEL or {}) do
		local list = if typeof(names) == "string" then { names } else names
		if typeof(list) == "table" and not hasImage(tostring(id)) and not folder:FindFirstChild(tostring(id)) then
			wanted[tostring(id)] = list
		end
	end
	local function sweep(): number
		local left = 0
		for id, list in pairs(wanted) do
			local hit: Instance?, hitName = nil, ""
			for _, name in ipairs(list) do
				hit = findInLibraries(tostring(name))
				if hit then hitName = tostring(name) break end
			end
			if hit then
				local ok, err = pcall(function()
					put(inertModel(hit :: Instance, id, hitName), "library")
				end)
				if not ok then warn("[ItemArt] " .. id .. ": " .. tostring(err)) end
				wanted[id] = nil
			else
				left += 1
			end
		end
		return left
	end
	sweep()
	print(("[ItemArt] %d item model(s) published to ReplicatedStorage.%s (wardrobe %d, tools %d, library %d)")
		:format(n, ItemArt.FOLDER, from.wardrobe or 0, from.tools or 0, from.library or 0))
	task.spawn(function()
		local t0 = os.clock()
		while next(wanted) ~= nil and os.clock() - t0 < RETRY_FOR do
			task.wait(3)
			if not folder.Parent then return end
			sweep()
		end
		if next(wanted) ~= nil then
			local missing = {}
			for id in pairs(wanted) do table.insert(missing, id) end
			table.sort(missing)
			warn("[ItemArt] no model found (card keeps its stand-in): " .. table.concat(missing, ", "))
		end
	end)
	return folder
end

return ItemArt
