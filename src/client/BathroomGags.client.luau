--!nonstrict
--[[
	BathroomGags (client), 2026-10-21. The local half of Services/BathroomGags:

	  THE HAND DRYER   when the server bumps this Player's BSDryerBlast, the
	                   dryer's blast pushes your own character away from the
	                   wall (BSDryerDir) for DRYER.PUSH_SECONDS, and your hair
	                   and hat flap for DRYER.HAIR_SECONDS. Your client owns
	                   your character's physics, so the push is done here; the
	                   flap is local (only you see your own hair flap; it is
	                   put back exactly as it was).
	  THE TERMINAL     every screen tagged BS_BathroomTerminal shows the live
	                   tickers (UI/MarketStore, the same prices as every other
	                   surface), rebuilt every TERMINAL.TEXT_EVERY s and only
	                   while the camera is within TERMINAL.RANGE studs.

	docs/WORLD_2026-10-21.md.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local player = Players.LocalPlayer
local TAG = "BS_BathroomTerminal"

local function BG(): any
	return Config.BATHROOM_GAGS or {}
end

local function num(v: any, d: number): number
	local n = tonumber(v)
	return if n == nil then d else n
end

-- ═════════════════════════════════════════════════════════════════════
-- the dryer
-- ═════════════════════════════════════════════════════════════════════
local function hairFlap(char: Model, seconds: number)
	local welds = {}
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") then
			local t = acc.AccessoryType
			if t == Enum.AccessoryType.Hair or t == Enum.AccessoryType.Hat then
				local handle = acc:FindFirstChild("Handle")
				local w = handle and handle:FindFirstChild("AccessoryWeld")
				if w and w:IsA("Weld") then
					table.insert(welds, { weld = w, c0 = w.C0, last = w.C0, seed = math.random() * 6 })
				end
			end
		end
	end
	if #welds == 0 then return end
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		local done = t >= seconds
		local fade = math.max(0, 1 - t / seconds)
		for _, w in ipairs(welds) do
			-- something else re-fitted it meanwhile: leave it alone
			if w.weld.Parent and w.weld.C0 == w.last then
				local nc = if done then w.c0
					else w.c0 * CFrame.Angles(math.sin(t * 31 + w.seed) * 0.14 * fade, 0, math.cos(t * 27 + w.seed) * 0.11 * fade)
				w.weld.C0 = nc
				w.last = nc
			end
		end
		if done then conn:Disconnect() end
	end)
end

local function blast()
	local D = BG().DRYER or {}
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) or hum.Sit or hum.Health <= 0 then return end
	local dir = player:GetAttribute("BSDryerDir")
	if typeof(dir) ~= "Vector3" then return end
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.1 then return end
	dir = dir.Unit
	local att = root:FindFirstChild("RootAttachment") or root:FindFirstChildOfClass("Attachment")
	if att then
		local lv = Instance.new("LinearVelocity")
		lv.Name = "BGG_DryerPush"
		lv.Attachment0 = att :: Attachment
		lv.MaxForce = num(D.PUSH_FORCE, 60000)
		-- World is the default RelativeTo; it is left alone on purpose
		lv.VectorVelocity = dir * num(D.PUSH, 46) + Vector3.new(0, num(D.UP, 6), 0)
		lv.Parent = root
		task.delay(num(D.PUSH_SECONDS, 0.35), function()
			if lv.Parent then lv:Destroy() end
		end)
	else
		root.AssemblyLinearVelocity = dir * num(D.PUSH, 46) + Vector3.new(0, num(D.UP, 6), 0)
	end
	hairFlap(char, num(D.HAIR_SECONDS, 1.0))
end

player:GetAttributeChangedSignal("BSDryerBlast"):Connect(blast)

-- ═════════════════════════════════════════════════════════════════════
-- the terminal
-- ═════════════════════════════════════════════════════════════════════
local MarketStore: any = nil
task.spawn(function()
	pcall(function()
		MarketStore = require(script.Parent:WaitForChild("UI", 10):WaitForChild("MarketStore", 10) :: ModuleScript)
	end)
end)

local AMBER = Color3.fromRGB(255, 176, 46)
local UP = Color3.fromRGB(76, 194, 126)
local DOWN = Color3.fromRGB(229, 88, 74)
local DIM = Color3.fromRGB(150, 156, 170)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)

type Screen = { host: BasePart, rows: { any }, last: number }
local screens: { [BasePart]: Screen } = {}

local function text(parent: Instance, name: string, pos: UDim2, size: UDim2, color: Color3, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.FontFace = MONO
	t.TextColor3 = color
	t.TextScaled = true
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.Text = ""
	t.Parent = parent
	return t
end

local function adopt(host: Instance)
	if not host:IsA("BasePart") or screens[host] then return end
	local gui = host:FindFirstChild("BGG_TermGui") or host:WaitForChild("BGG_TermGui", 5)
	if not gui then return end
	local bg = Instance.new("Frame")
	bg.Name = "Screen"
	bg.BackgroundColor3 = Color3.fromRGB(6, 8, 14)
	bg.BorderSizePixel = 0
	bg.Size = UDim2.fromScale(1, 1)
	bg.Parent = gui
	local head = text(bg, "Head", UDim2.fromScale(0.04, 0.03), UDim2.fromScale(0.92, 0.11), AMBER)
	head.Text = "THE WASHROOM TERMINAL"
	local n = math.max(1, math.floor(num(gui:GetAttribute("BSRows"), 5)))
	local rows = {}
	local top, h = 0.18, 0.62 / n
	for i = 1, n do
		local y = top + (i - 1) * h
		rows[i] = {
			sym = text(bg, "Sym" .. i, UDim2.fromScale(0.04, y), UDim2.fromScale(0.24, h * 0.8), AMBER),
			price = text(bg, "Price" .. i, UDim2.fromScale(0.3, y), UDim2.fromScale(0.36, h * 0.8), Color3.new(1, 1, 1),
				Enum.TextXAlignment.Right),
			chg = text(bg, "Chg" .. i, UDim2.fromScale(0.68, y), UDim2.fromScale(0.28, h * 0.8), UP, Enum.TextXAlignment.Right),
		}
	end
	local foot = text(bg, "Foot", UDim2.fromScale(0.04, 0.86), UDim2.fromScale(0.92, 0.08), DIM)
	foot.Text = (BG().TERMINAL or {}).FOOT or "MARKETS NEVER CLOSE. NEITHER DOES THIS."
	screens[host] = { host = host, rows = rows, last = -math.huge }
end

local function fill(s: Screen)
	local assets = Config.ASSETS or {}
	for i, r in ipairs(s.rows) do
		local a = assets[i]
		if a then
			local p = (MarketStore and MarketStore.price and MarketStore.price(i)) or a.startPrice or 0
			local pct = (MarketStore and MarketStore.changePct and MarketStore.changePct(i)) or 0
			local sym = string.upper(tostring(a.id))
			local price = if MarketStore and MarketStore.formatPrice then MarketStore.formatPrice(i, p) else string.format("%.2f", p)
			local chg = string.format("%s%.2f%%", if pct >= 0 then "+" else "-", math.abs(pct))
			if r.sym.Text ~= sym then r.sym.Text = sym end
			if r.price.Text ~= price then r.price.Text = price end
			if r.chg.Text ~= chg then r.chg.Text = chg end
			local col = if pct >= 0 then UP else DOWN
			if r.chg.TextColor3 ~= col then r.chg.TextColor3 = col end
		end
	end
end

for _, h in ipairs(CollectionService:GetTagged(TAG)) do task.spawn(adopt, h) end
CollectionService:GetInstanceAddedSignal(TAG):Connect(function(h) task.spawn(adopt, h) end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(h)
	screens[h :: BasePart] = nil
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.5 then return end
	acc = 0
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local T = BG().TERMINAL or {}
	local range, every = num(T.RANGE, 40), num(T.TEXT_EVERY, 2)
	local now = os.clock()
	for host, s in pairs(screens) do
		if not host.Parent then
			screens[host] = nil
		elseif (host.Position - cam.CFrame.Position).Magnitude <= range and now - s.last >= every then
			s.last = now
			fill(s)
		end
	end
end)
