--!nonstrict
--[[
	NpcContactSheet — the whole cast and every costume, standing in rows,
	labelled, so the owner can judge the people without waiting for the
	scene that uses each one.

	The cast lives in ServerStorage.SetPieces (NpcFactory publishes it
	there), which nobody can see in a playtest. The costumes do not exist
	at all until an event puts one on a player. This lays out:

	  row 1  THE FLOOR    SEC_Agent, SET_Officer, COP_Officer (the approved R6
	                      cop, as the reference the R15 officer is judged
	                      against), the three interns, the waiter, the
	                      bodyguard, the pitchman, the plumber, the courier
	  row 2  THE CROWD    the hype men, the bottle girls, the sunbathers
	  row 3  COSTUMES     one mannequin per NpcFactory.COSTUME_KINDS entry,
	                      from ServerStorage.BS_CostumeMannequins

	Each clone is INERT (every part anchored and CanCollide / CanQuery /
	CanTouch off, scripts destroyed, the Humanoid's state machine off, its
	name and health hidden, ActorCollision.actor) and carries a BillboardGui:
	navy card, gold edge, the name in WHITE at 18 px, the measurements in
	gold at 16 px (DESIGN_SYSTEM: grey the label, never the value; nothing
	under 14 px).

	── API ────────────────────────────────────────────────────────────
	    NpcContactSheet.build(origin: CFrame?, opts?) -> Folder   YIELDS
	        Workspace.BS_NpcSheet, rebuilt from scratch. Rows run along
	        origin's +X and stack along its +Z; every rig stands with its
	        soles on origin's plane and faces origin's LookVector (-Z), i.e.
	        towards a viewer standing in front of row 1 — the folder's
	        ViewFrom / LookAt attributes are that spot. Waits (bounded) for
	        NpcFactory's install and builds the mannequins if they are
	        missing. opts.floor = true lays a navy slab under it (the default
	        when no origin is given: the default origin is open air).
	    NpcContactSheet.teardown() -> boolean
	    NpcContactSheet.get() -> Folder?
	    NpcContactSheet.models() -> { Model | string }   DOES NOT YIELD
	        The contract Server.Dev.PreviewRoom probes (models / rigs / list /
	        entries / templates, first that exists). Cast names (PreviewRoom
	        looks them up in SetPieces and shows each once) plus whichever
	        mannequins are already built; if any are missing it starts
	        building them in the background, so the next preview has them.
	        In Studio NpcFactory builds them straight after the cast anyway.
	Folder attributes: Items, Rows, ViewFrom, LookAt, Origin, Missing.

	Dev only. Reads nothing and writes nothing of the game's state.
]]

local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ActorCollision = nil
do
	local ok, m = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ActorCollision"))
	end)
	if ok then ActorCollision = m end
end

local NpcContactSheet = {}

NpcContactSheet.FOLDER = "BS_NpcSheet"

local DEFAULT_ORIGIN = CFrame.new(0, 300, 300)
local PITCH = 6          -- studs between rigs in a row
local ROW_GAP = 11       -- studs between rows
local SIGN_W = 7         -- the row sign's cell
local VIEW_BACK = 14     -- the viewer stands this far in front of row 1
local WAIT_CAST = 20     -- seconds build() waits for NpcFactory

local NAVY = Color3.fromRGB(38, 50, 74)
local GOLD = Color3.fromRGB(212, 175, 55)
local WHITE = Color3.fromRGB(245, 245, 242)

local ROW_TITLES = { "THE FLOOR", "THE CROWD", "COSTUMES" }

local function factory(): any
	local server = ServerScriptService:FindFirstChild("Server")
	local services = server and server:FindFirstChild("Services")
	local m = services and services:FindFirstChild("NpcFactory")
	if not (m and m:IsA("ModuleScript")) then return nil end
	local ok, mod = pcall(require, m)
	if ok and type(mod) == "table" then return mod end
	warn("[NpcContactSheet] NpcFactory did not load: " .. tostring(mod))
	return nil
end

-- The rows, as { { title, items = { { name, template } } } }.
local function rows(f: any): { any }
	local sp = ServerStorage:FindFirstChild("SetPieces")
	local out = { { title = ROW_TITLES[1], items = {} }, { title = ROW_TITLES[2], items = {} },
		{ title = ROW_TITLES[3], items = {} } }
	local missing = {}
	for _, spec in ipairs(f.CAST) do
		local row = out[spec.row or 1] or out[1]
		local t = sp and sp:FindFirstChild(spec.name)
		if t and t:IsA("Model") then
			table.insert(row.items, { name = spec.name, template = t })
		else
			table.insert(missing, spec.name)
		end
		if spec.name == "SET_Officer" then
			local cop = ServerStorage:FindFirstChild("COP_Officer")
			if cop and cop:IsA("Model") then
				table.insert(row.items, { name = "COP_Officer", template = cop })
			end
		end
	end
	local mq = ServerStorage:FindFirstChild(f.MANNEQUIN_FOLDER)
	for _, kind in ipairs(f.COSTUME_KINDS) do
		local m = mq and mq:FindFirstChild("COS_" .. kind)
		if m and m:IsA("Model") then
			table.insert(out[3].items, { name = kind, template = m })
		else
			table.insert(missing, "COS_" .. kind)
		end
	end
	return out, missing
end

function NpcContactSheet.models(): { any }
	local out = {}
	local f = factory()
	if not f then return out end
	local sp = ServerStorage:FindFirstChild("SetPieces")
	for _, name in ipairs(f.names()) do
		if sp and sp:FindFirstChild(name) then table.insert(out, name) end
	end
	local mq = ServerStorage:FindFirstChild(f.MANNEQUIN_FOLDER)
	local have = 0
	for _, kind in ipairs(f.COSTUME_KINDS) do
		local m = mq and mq:FindFirstChild("COS_" .. kind)
		if m and m:IsA("Model") then
			have += 1
			table.insert(out, m)
		end
	end
	if have < #f.COSTUME_KINDS and f.isDone() then
		task.spawn(function()
			pcall(f.buildMannequins)
		end)
	end
	return out
end

-- ── making a clone inert ───────────────────────────────────────────────
local function prepare(m: Model)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = false
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		local h: any = hum
		pcall(function() h.EvaluateStateMachine = false end)
	end
	if ActorCollision then
		pcall(ActorCollision.actor, m)
	end
end

-- Lowest Y of the rig's BODY (its soles), falling back to the bounding box.
local BODY = { "LeftFoot", "RightFoot", "Left Leg", "Right Leg", "LowerTorso", "Torso" }
local function soles(m: Model): number
	local lo = math.huge
	for _, n in ipairs(BODY) do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local cf, h = p.CFrame, p.Size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						lo = math.min(lo, (cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)).Y)
					end
				end
			end
		end
	end
	if lo == math.huge then
		local cf, size = m:GetBoundingBox()
		lo = cf.Position.Y - size.Y / 2
	end
	return lo
end

local function accessoryCount(m: Instance): number
	local n = 0
	for _, c in ipairs(m:GetChildren()) do
		if c:IsA("Accessory") then n += 1 end
	end
	return n
end

-- ── labels ─────────────────────────────────────────────────────────────
local function card(host: BasePart, above: number, title: string, sub: string, wide: boolean?): BillboardGui
	local g = Instance.new("BillboardGui")
	g.Name = "NPC_Label"
	g.Adornee = host
	g.Size = UDim2.fromOffset(if wide then 260 else 230, 62)
	g.StudsOffsetWorldSpace = Vector3.new(0, above, 0)
	g.MaxDistance = 90
	g.LightInfluence = 0
	g.AlwaysOnTop = false
	g.ResetOnSpawn = false
	g.Parent = host

	local bg = Instance.new("Frame")
	bg.Name = "BG"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = NAVY
	bg.BorderSizePixel = 0
	bg.Parent = g
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = bg

	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(10, 6)
	name.Size = UDim2.new(1, -20, 0, 24)
	name.Font = Enum.Font.GothamBold
	-- TextWrapped first, fixed size (this place's default TextSize is 8)
	name.TextWrapped = false
	name.TextSize = 18
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.TextColor3 = WHITE
	name.Text = title
	name.Parent = bg

	local info = Instance.new("TextLabel")
	info.Name = "Info"
	info.BackgroundTransparency = 1
	info.Position = UDim2.fromOffset(10, 32)
	info.Size = UDim2.new(1, -20, 0, 22)
	info.Font = Enum.Font.GothamMedium
	info.TextWrapped = false
	info.TextSize = 16
	info.TextTruncate = Enum.TextTruncate.AtEnd
	info.TextColor3 = GOLD
	info.Text = sub
	info.Parent = bg
	return g
end

local function anchorPart(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, visible: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = visible
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = if visible then 0 else 1
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- ── build ──────────────────────────────────────────────────────────────
function NpcContactSheet.get(): Folder?
	local f = Workspace:FindFirstChild(NpcContactSheet.FOLDER)
	if f and f:IsA("Folder") then return f end
	return nil
end

function NpcContactSheet.teardown(): boolean
	local had = false
	local f = Workspace:FindFirstChild(NpcContactSheet.FOLDER)
	while f do
		had = true
		f:Destroy()
		f = Workspace:FindFirstChild(NpcContactSheet.FOLDER)
	end
	return had
end

function NpcContactSheet.build(origin: CFrame?, opts: any?): Folder
	local o: CFrame = if typeof(origin) == "CFrame" then origin else DEFAULT_ORIGIN
	local options = if type(opts) == "table" then opts else {}
	local wantFloor = if options.floor ~= nil then options.floor == true else typeof(origin) ~= "CFrame"

	local f = factory()
	if f then
		f.install()   -- idempotent: a no-op when Main already started it
		local deadline = os.clock() + WAIT_CAST
		while not f.isDone() and os.clock() < deadline do task.wait(0.25) end
		pcall(f.buildMannequins)
	end

	NpcContactSheet.teardown()
	local folder = Instance.new("Folder")
	folder.Name = NpcContactSheet.FOLDER
	local items = Instance.new("Folder")
	items.Name = "Items"
	items.Parent = folder
	local stage = Instance.new("Folder")
	stage.Name = "Stage"
	stage.Parent = folder

	local list, missing = {}, {}
	if f then
		list, missing = rows(f)
	else
		table.insert(missing, "NpcFactory")
	end

	local placed, maxW, nRows = 0, 0, 0
	for _, row in ipairs(list) do
		if #row.items > 0 then
			nRows += 1
			local z = (nRows - 1) * ROW_GAP
			-- the row's sign: an invisible post carrying a wide card
			local post = anchorPart(stage, "NPC_RowSign", Vector3.new(1, 1, 1),
				o * CFrame.new(SIGN_W / 2, 3, z), NAVY, false)
			card(post, 0, row.title, ("%d on the sheet"):format(#row.items), true)
			for i, it in ipairs(row.items) do
				local ok, clone = pcall(function()
					local was = it.template.Archivable
					it.template.Archivable = true
					local c = it.template:Clone()
					it.template.Archivable = was
					return c
				end)
				if ok and clone and clone:IsA("Model") then
					clone.Name = it.name
					prepare(clone)
					local height = 0
					local lo = soles(clone)
					local pivot = clone:GetPivot()
					local x = SIGN_W + (i - 0.5) * PITCH
					local target = o * CFrame.new(x, pivot.Position.Y - lo, z)
					clone:PivotTo(target)
					local bbCF, bbSize = clone:GetBoundingBox()
					height = bbSize.Y
					local top = bbCF.Position.Y + bbSize.Y / 2
					local root = clone:FindFirstChild("HumanoidRootPart") or clone.PrimaryPart
					local hum = clone:FindFirstChildOfClass("Humanoid")
					local rigType = if hum then (if hum.RigType == Enum.HumanoidRigType.R15 then "R15" else "R6") else "-"
					local sub = ("%s · %d acc · %.2f st"):format(rigType, accessoryCount(clone), height)
					if root and root:IsA("BasePart") then
						card(root, top - root.Position.Y + 1.6, it.name, sub, false)
					end
					clone:SetAttribute("SheetItem", true)
					clone:SetAttribute("SheetName", it.name)
					clone:SetAttribute("SheetRow", row.title)
					clone.Parent = items
					placed += 1
					maxW = math.max(maxW, x + PITCH / 2)
				else
					table.insert(missing, it.name)
				end
			end
		end
	end

	if wantFloor then
		local w = math.max(maxW, SIGN_W + PITCH) + 4
		local d = math.max(nRows, 1) * ROW_GAP + VIEW_BACK + 4
		anchorPart(stage, "NPC_Floor", Vector3.new(w, 1, d),
			o * CFrame.new(w / 2 - 2, -0.5, (math.max(nRows, 1) * ROW_GAP) / 2 - (VIEW_BACK + 4) / 2),
			NAVY, true)
	end

	local view = o * CFrame.new(math.max(maxW, PITCH) / 2, 0, -VIEW_BACK)
	folder:SetAttribute("Items", placed)
	folder:SetAttribute("Rows", nRows)
	folder:SetAttribute("Origin", o.Position)
	folder:SetAttribute("ViewFrom", view.Position)
	folder:SetAttribute("LookAt", (o * CFrame.new(math.max(maxW, PITCH) / 2, 0, 0)).Position)
	folder:SetAttribute("Missing", table.concat(missing, ", "))
	folder.Parent = Workspace
	return folder
end

return NpcContactSheet
