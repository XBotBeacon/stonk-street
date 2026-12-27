--!strict
--[[
	ItemArt (client) — OCT6 ITEM ART (2026-10-07): a real picture of the item
	on every shop card and CAREER reward card, without waiting for the
	owner's 103 images.

	Where a card's picture comes from, first match wins:

	  1. IMAGE   Config.ITEM_ART[id] = "rbxassetid://…" — the owner's
	             uploaded art (docs/IMAGE_STYLE_GUIDE.md). Empty today.
	  2. THUMB   a Marketplace cosmetic (`asset` on its Config.COSMETICS row:
	             MONEY_SPREAD, MONEY_PILE, BLACK_POLO): Roblox's own catalog
	             thumbnail, rbxthumb://type=Asset&id=<id>&w=420&h=420.
	  3. MODEL   a ViewportFrame "photo" of the item's real 3D model, from
	             ReplicatedStorage.BS_ItemArt (Services/ItemArt copies the
	             Wardrobe props / worn pieces, the tool templates and the
	             Config.ITEM_ART_MODEL library models there at boot; the
	             client cannot see ServerStorage). A model that arrives after
	             the card was built is swapped in when it lands.
	  4. nothing: the card keeps its drawn stand-in (ShopKit.placeholderArt,
	             MenuCareer's ART shapes).

	Config.ITEM_ART_ALIAS[id] = otherId borrows another item's picture (a
	pass shows one of its suits, A Round For The Floor shows the champagne).
	Config.ITEM_ART_VIEW[id] = { yaw, pitch, zoom } turns a photo whose
	front is not the model's -Z face.

	The photo: a 3/4 camera fitted to the bounding box of the model's
	visible parts, soft light (Ambient / LightColor / LightDirection), a
	transparent background so the sticker plate's colour shows. The fitted
	camera and the prepared model are cached per id; each card clones the
	cached model once and never rebuilds it on a refresh.

	  ItemArt.attach(holder, id, onReal) -> boolean
	      Puts the picture in `holder` (filling it) and calls onReal(pic)
	      so the caller can hide its stand-in. True if a picture went in
	      now; false if not (yet). Once per holder. `holder`'s attribute
	      BSDim = true fades the picture (a locked card).
	  ItemArt.viewport(parent, model, view?) -> ViewportFrame
	      The shared photo helper: frames any model in a new ViewportFrame.
	  ItemArt.source(id) -> ("image" | "thumb" | "model" | nil, value)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local okCfg, Config = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
end)
local cfg: any = if okCfg then Config else {}

local ItemArt = {}

ItemArt.FOLDER = "BS_ItemArt"
ItemArt.DIM = 0.45            -- picture transparency on a locked card
local FOV = 26
local MARGIN = 1.1            -- breathing room round the fitted box
local YAW, PITCH = 32, 20     -- degrees: the default 3/4 view, from the -Z front

-- ─────────────────────────────────────────────────────────────────────
-- config lookups
-- ─────────────────────────────────────────────────────────────────────
local function cosmeticRow(id: string): any?
	for _, list in ipairs({ cfg.COSMETICS or {}, cfg.PASS_COSMETICS or {} }) do
		for _, c in ipairs(list) do
			if c.id == id then return c end
		end
	end
	return nil
end

local function resolveId(id: string): string
	local alias = cfg.ITEM_ART_ALIAS or {}
	local cur = id
	for _ = 1, 4 do
		local nxt = alias[cur]
		if typeof(nxt) ~= "string" or nxt == "" or nxt == cur then break end
		cur = nxt
	end
	return cur
end

local function folder(): Instance?
	return ReplicatedStorage:FindFirstChild(ItemArt.FOLDER)
end

function ItemArt.source(id: string): (string?, any)
	local src = resolveId(tostring(id))
	local img = (cfg.ITEM_ART or {})[src]
	if typeof(img) == "string" and #img > 0 then return "image", img end
	local row = cosmeticRow(src)
	local asset = row and tonumber(row.asset)
	if asset and asset > 0 then
		return "thumb", ("rbxthumb://type=Asset&id=%d&w=420&h=420"):format(asset)
	end
	local f = folder()
	local m = f and f:FindFirstChild(src)
	if m and m:IsA("Model") then return "model", m end
	return nil, nil
end

-- ─────────────────────────────────────────────────────────────────────
-- the photo
-- ─────────────────────────────────────────────────────────────────────
type Shot = { model: Model, cam: CFrame }
local shots: { [string]: Shot } = {}

local function visibleParts(m: Instance): { BasePart }
	local out = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.98 then table.insert(out, d) end
	end
	return out
end

-- the world-space corners of every visible part's box
local function corners(parts: { BasePart }): { Vector3 }
	local out = {}
	for _, p in ipairs(parts) do
		local h = p.Size / 2
		for _, sx in ipairs({ -1, 1 }) do
			for _, sy in ipairs({ -1, 1 }) do
				for _, sz in ipairs({ -1, 1 }) do
					table.insert(out, (p.CFrame * CFrame.new(h.X * sx, h.Y * sy, h.Z * sz)).Position)
				end
			end
		end
	end
	return out
end

--[[
	The camera that fits every corner: look along the 3/4 direction at the
	box centre and back off until the widest corner is inside the frustum:
	a corner `along` studs past the centre (away from the camera) and
	`side` studs off-axis needs d >= side / tan(fov/2) - along. Square
	viewport: the cards keep a 1:1 art box.
]]
local function fitCamera(model: Model, view: any?): CFrame?
	local pts = corners(visibleParts(model))
	if #pts == 0 then return nil end
	local lo, hi = pts[1], pts[1]
	for _, p in ipairs(pts) do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local centre = (lo + hi) / 2
	local yaw = math.rad(tonumber(view and view.yaw) or YAW)
	local pitch = math.rad(tonumber(view and view.pitch) or PITCH)
	-- from the centre toward the camera: in front (-Z), turned by yaw, raised by pitch
	local toCam = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	local look = -toCam
	local frame = CFrame.lookAt(Vector3.zero, look)
	local right, up = frame.RightVector, frame.UpVector
	local t = math.tan(math.rad(FOV / 2))
	local d = 0.5
	for _, p in ipairs(pts) do
		local rel = p - centre
		local along = rel:Dot(look)     -- + is away from the camera
		local need = math.max(math.abs(rel:Dot(right)), math.abs(rel:Dot(up))) / t - along
		if need > d then d = need end
	end
	d *= MARGIN / math.max(tonumber(view and view.zoom) or 1, 0.1)
	return CFrame.lookAt(centre + toCam * d, centre)
end

local function shotFor(id: string, model: Model): Shot?
	-- the cache holds its own copy (never parented) and the fitted camera
	local s = shots[id]
	if s then return s end
	local ok, copy = pcall(function() return model:Clone() end)
	if not ok or not copy then return nil end
	local view = (cfg.ITEM_ART_VIEW or {})[id]
	local cam = fitCamera(copy, view)
	if not cam then
		copy:Destroy()
		return nil
	end
	s = { model = copy, cam = cam }
	shots[id] = s
	return s
end

local function newViewport(parent: Instance): ViewportFrame
	local vpf = Instance.new("ViewportFrame")
	vpf.Name = "ItemPic"
	vpf.BackgroundTransparency = 1
	vpf.BorderSizePixel = 0
	vpf.Size = UDim2.fromScale(1, 1)
	vpf.Ambient = Color3.fromRGB(196, 198, 210)
	vpf.LightColor = Color3.fromRGB(255, 248, 236)
	vpf.LightDirection = Vector3.new(0.45, -1, 0.75)
	vpf.Parent = parent
	return vpf
end

-- The shared helper: a ViewportFrame in `parent` photographing a copy of
-- `model` with the fitted 3/4 camera.
function ItemArt.viewport(parent: Instance, model: Model, view: any?): ViewportFrame
	local vpf = newViewport(parent)
	local cam = Instance.new("Camera")
	cam.FieldOfView = FOV
	cam.Parent = vpf
	vpf.CurrentCamera = cam
	local copy = model:Clone()
	cam.CFrame = fitCamera(copy, view) or CFrame.lookAt(Vector3.new(0, 2, -8), Vector3.zero)
	copy.Parent = vpf
	return vpf
end

local function viewportFor(parent: Instance, id: string, model: Model): ViewportFrame?
	local s = shotFor(id, model)
	if not s then return nil end
	local vpf = newViewport(parent)
	local cam = Instance.new("Camera")
	cam.FieldOfView = FOV
	cam.CFrame = s.cam
	cam.Parent = vpf
	vpf.CurrentCamera = cam
	s.model:Clone().Parent = vpf
	return vpf
end

-- ─────────────────────────────────────────────────────────────────────
-- attach
-- ─────────────────────────────────────────────────────────────────────
local function dimOf(holder: Instance): number
	return if holder:GetAttribute("BSDim") == true then ItemArt.DIM else 0
end

local function build(holder: GuiObject, id: string): GuiObject?
	local kind, value = ItemArt.source(id)
	local src = resolveId(id)
	local pic: GuiObject? = nil
	if kind == "image" or kind == "thumb" then
		local img = Instance.new("ImageLabel")
		img.Name = "ItemPic"
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.Size = UDim2.fromScale(1, 1)
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = value
		img.ImageTransparency = dimOf(holder)
		img.Parent = holder
		pic = img
	elseif kind == "model" then
		local vpf = viewportFor(holder, src, value)
		if vpf then
			vpf.ImageTransparency = dimOf(holder)
			pic = vpf
		end
	end
	if pic then
		local p = pic :: GuiObject
		holder:GetAttributeChangedSignal("BSDim"):Connect(function()
			local t = dimOf(holder)
			if p:IsA("ImageLabel") then p.ImageTransparency = t
			elseif p:IsA("ViewportFrame") then p.ImageTransparency = t end
		end)
	end
	return pic
end

-- holders still waiting for a model, by the resolved id
local pending: { [string]: { { holder: GuiObject, id: string, onReal: (GuiObject) -> () } } } = {}

local function landed(child: Instance)
	local list = pending[child.Name]
	if not list then return end
	pending[child.Name] = nil
	for _, w in ipairs(list) do
		if w.holder.Parent and not w.holder:GetAttribute("BSItemArt") then
			local pic = build(w.holder, w.id)
			if pic then
				w.holder:SetAttribute("BSItemArt", true)
				pcall(w.onReal, pic)
			end
		end
	end
end

local hooked: Instance? = nil
local function hook(f: Instance)
	if hooked == f then return end
	hooked = f
	f.ChildAdded:Connect(landed)
	for _, c in ipairs(f:GetChildren()) do landed(c) end
end
do
	local f = folder()
	if f then hook(f) end
	ReplicatedStorage.ChildAdded:Connect(function(c)
		if c.Name == ItemArt.FOLDER then hook(c) end
	end)
end

function ItemArt.attach(holder: GuiObject, id: string, onReal: (GuiObject) -> ()): boolean
	if holder:GetAttribute("BSItemArt") or holder:GetAttribute("BSItemArtWait") then return false end
	id = tostring(id)
	local ok, pic = pcall(build, holder, id)
	if ok and pic then
		holder:SetAttribute("BSItemArt", true)
		pcall(onReal, pic)
		return true
	end
	if not ok then warn("[ItemArt] " .. id .. ": " .. tostring(pic)) end
	-- not here (yet): the model may still be on its way from the server
	holder:SetAttribute("BSItemArtWait", true)
	local src = resolveId(id)
	local list = {}
	for _, w in ipairs(pending[src] or {}) do
		if w.holder.Parent then table.insert(list, w) end   -- drop cards that are gone
	end
	table.insert(list, { holder = holder, id = id, onReal = onReal })
	pending[src] = list
	return false
end

return ItemArt
