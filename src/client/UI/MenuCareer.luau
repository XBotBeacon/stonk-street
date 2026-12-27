--!strict
--[[
	MenuCareer — OCT6 CAREER (2026-10-06). The CAREER tab: the owner's pick
	"career option 1" in docs/mockups/ui_directions.html (classes .badge
	.ava .track .rw .card .plate), built in Roblox UI.

	  THE STAFF BADGE   a white lanyard ID card, dark 3 px outline, tilted
	                    -1.5 degrees, hard offset shadow, a blue strap down
	                    from the top. Left: the player (a ViewportFrame clone
	                    of their character as dressed now; the avatar-bust
	                    thumbnail if there is no character; a drawn stand-in
	                    if neither loads). Right: STONK STREET · STAFF, the
	                    display name, the rank in a gold pill, "Next: ..."
	                    and a chunky green progress bar.
	  THE REWARD STRIP  one sticker card per rank (the shop's sticker
	                    language: white border, coloured plate, a tilt, a
	                    hard shadow). Claimed: desaturated, a green tick.
	                    Reached and unclaimed, or the current rank: a gold
	                    ring, and CLAIM when there is something to claim.
	                    Not reached: darkened, a small gold lock.

	Rewards are Config.CAREER_REWARDS (existing Cash cosmetics and Cash);
	the claim is `profile.careerClaim` through PartyQuery, answered by
	Services/Retention (idempotent, saved in the profile's retention.career).

	Installed by Menu.new (`MenuCareer.install(menu)`, pcall'd). It adds
	`menu.screens.CAREER`; the rail's CAREER item calls `menu:show`.
	Everything is sized and placed in Scale; Offset only for strokes and
	padding. Text sizes are logical px on the menu's 760-tall canvas, so the
	floor of 13 is 14.4 px at 1393x841.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config) :: any
local Format = require(Shared.Format) :: any
local Remotes = require(Shared.Remotes) :: any
local Names = require(Shared:WaitForChild("Names")) :: any
local Rules = require(Shared:WaitForChild("RetentionRules")) :: any

local Sfx = require(script.Parent:WaitForChild("Sfx")) :: any
-- OCT6 ITEM ART: the real item picture over the drawn stand-in (UI/ItemArt)
local okArt, ItemArt = pcall(function() return require(script.Parent:WaitForChild("ItemArt", 5) :: ModuleScript) end)

local MenuCareer = {}

local player = Players.LocalPlayer

-- ─────────────────────────────────────────────────────────────────────
-- the mock's palette (ui_directions.html :root)
-- ─────────────────────────────────────────────────────────────────────
local function hex(h: string): Color3
	return Color3.fromHex(h)
end
local INK = hex("#05081A")
local WHITE = Color3.new(1, 1, 1)
local GOLD1, GOLD2, GOLD3 = hex("#FFF1B8"), hex("#F5C542"), hex("#C8891E")
local CASH, CASH_D = hex("#36D965"), hex("#14923A")
local BLUE, BLUE_D = hex("#3C8DFF"), hex("#1B4FB8")
local LOSS = hex("#FF3B4E")

-- plate colours, top -> bottom (.g .b .p .k .y)
-- OCT6 POLISH (2026-10-07): "too bright". The mock's candy plates are now
-- the shop's deeper jewel tones (about 60-70% saturation, darker feet).
local PLATES: { [string]: { Color3 } } = {
	g = { hex("#3FAE6A"), hex("#1A6B3E") },
	b = { hex("#4A86D4"), hex("#1E3F8C") },
	p = { hex("#8A6CCC"), hex("#46298C") },
	k = { hex("#C2648F"), hex("#7A2452") },
	y = { hex("#D9B24E"), hex("#93661C") },
}
local PLATE_OF: { [string]: string } = {
	INTERN = "g", ANALYST = "b", ASSOCIATE = "y", VP = "p", DIRECTOR = "k", MD = "b", PARTNER = "y",
}
local TILTS = { -2, 1.5, -1, 2, -1.5, 1, -2 }

local DISPLAY = Font.fromEnum(Enum.Font.FredokaOne)
local BODY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

-- OCT6 TONE (2026-10-07): "too fun, not formal enough, too loud". Builder
-- Sans (Bold / Medium) instead of FredokaOne; the strip's tilt at most
-- 0.8 deg; thin outlines, soft short shadows, 8 px corners; the rank a navy
-- chip with a gold hairline; the claim button a flat deep green.
DISPLAY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
for i, t in ipairs(TILTS) do TILTS[i] = t * 0.4 end   -- -2..2 -> -0.8..0.8
local NAVY_CHIP = hex("#14214A")
local DEEP_GREEN, DEEP_GREEN_D = hex("#2E8A58"), hex("#1C5E3B")

-- ─────────────────────────────────────────────────────────────────────
-- primitives (Scale everywhere; Offset only for strokes and padding)
-- ─────────────────────────────────────────────────────────────────────
local function frame(parent: Instance, name: string, colour: Color3?, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or WHITE
	f.BackgroundTransparency = if colour then (alpha or 0) else 1
	f.Parent = parent
	return f
end

local function place(g: GuiObject, x: number, y: number, w: number, h: number, ax: number?, ay: number?)
	g.AnchorPoint = Vector2.new(ax or 0, ay or 0)
	g.Position = UDim2.fromScale(x, y)
	g.Size = UDim2.fromScale(w, h)
end

local function corner(g: Instance, px: number?, scale: number?)
	local c = Instance.new("UICorner")
	local p = px or 8
	if p > 8 then p = 8 end   -- OCT6 TONE: 8 px corners
	c.CornerRadius = if scale then UDim.new(scale, 0) else UDim.new(0, p)
	c.Parent = g
	return c
end

local function edge(g: Instance, thick: number?, colour: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = colour or INK
	-- OCT6 TONE: thin outlines (a 2-3 px ask is 1.5 now)
	local t = thick or 1.5
	if t > 1.5 then t = math.clamp(t * 0.5, 1.5, 2) end
	s.Thickness = t
	s.Parent = g
	return s
end

local function grad(g: Instance, a: Color3, b: Color3, mid: Color3?): UIGradient
	local u = Instance.new("UIGradient")
	u.Rotation = 90
	if mid then
		u.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(0.55, mid), ColorSequenceKeypoint.new(1, b),
		})
	else
		u.Color = ColorSequence.new(a, b)
	end
	u.Parent = g
	return u
end

local function text(parent: Instance, name: string, str: string, size: number, colour: Color3?, face: Font?, outline: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face or DISPLAY
	t.Text = str
	t.TextSize = size
	t.TextColor3 = colour or WHITE
	t.TextXAlignment = Enum.TextXAlignment.Center
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Parent = parent
	if outline and outline > 0 then
		local s = Instance.new("UIStroke")
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Color = INK
		s.Thickness = math.min(outline, 1)   -- OCT6 TONE: 1 px, softened
		s.Transparency = 0.3
		s.Parent = t
	end
	return t
end

-- navy / white shirt / navy: a jacket over a shirt, left to right
local function stripes(g: Instance)
	local u = Instance.new("UIGradient")
	u.Rotation = 0
	u.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex("#1A2A66")), ColorSequenceKeypoint.new(0.41, hex("#1A2A66")),
		ColorSequenceKeypoint.new(0.42, WHITE), ColorSequenceKeypoint.new(0.58, WHITE),
		ColorSequenceKeypoint.new(0.59, hex("#1A2A66")), ColorSequenceKeypoint.new(1, hex("#1A2A66")),
	})
	u.Parent = g
end

local function pad(g: Instance, px: number)
	local p = Instance.new("UIPadding")
	local u = UDim.new(0, px)
	p.PaddingTop, p.PaddingBottom, p.PaddingLeft, p.PaddingRight = u, u, u, u
	p.Parent = g
end

local function desat(c: Color3, k: number, bright: number): Color3
	local l = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	local function m(v: number): number return math.clamp((v + (l - v) * k) * bright, 0, 1) end
	return Color3.new(m(c.R), m(c.G), m(c.B))
end

-- OCT6 TONE: calmer plates: a fifth less saturation, a touch darker
for _, pair in pairs(PLATES) do
	pair[1] = desat(pair[1], 0.22, 0.9)
	pair[2] = desat(pair[2], 0.22, 0.9)
end

-- ─────────────────────────────────────────────────────────────────────
-- drawn reward pictures (stand-ins until the item pictures exist; the
-- same idea as the mock's CSS drawings). Each fills `box` in Scale.
-- ─────────────────────────────────────────────────────────────────────
local function blob(box: Instance, name: string, colour: Color3, x: number, y: number, w: number, h: number, rot: number?, round: number?): Frame
	local f = frame(box, name, colour)
	place(f, x, y, w, h, 0.5, 0.5)
	f.Rotation = rot or 0
	corner(f, nil, round or 0.18)
	edge(f, 2)
	return f
end

local ART: { [string]: (Frame) -> () } = {}

ART.suit = function(box)
	local body = blob(box, "Suit", WHITE, 0.5, 0.55, 0.5, 0.85, 0, 0.16)
	stripes(body)
	blob(box, "Tie", LOSS, 0.5, 0.48, 0.09, 0.5, 0, 0.1)
end

ART.bills = function(box)
	blob(box, "Bill1", hex("#1FA84A"), 0.45, 0.6, 0.72, 0.42, -8, 0.12)
	blob(box, "Bill2", hex("#3CC965"), 0.5, 0.55, 0.72, 0.42, 3, 0.12)
	local top = blob(box, "Bill3", hex("#7BF29C"), 0.54, 0.48, 0.72, 0.42, -2, 0.12)
	text(top, "Sign", "$", 18, hex("#0B4A1F")).Size = UDim2.fromScale(1, 1)
	blob(box, "Band", GOLD2, 0.5, 0.52, 0.13, 0.62, -2, 0.1)
end

ART.plant = function(box)
	blob(box, "LeafL", hex("#3FBF5A"), 0.36, 0.38, 0.2, 0.5, -35, 0.5)
	blob(box, "LeafR", hex("#3FBF5A"), 0.64, 0.38, 0.2, 0.5, 35, 0.5)
	blob(box, "LeafM", hex("#5BEA86"), 0.5, 0.3, 0.2, 0.55, 0, 0.5)
	blob(box, "Pot", hex("#D9733A"), 0.5, 0.78, 0.44, 0.34, 0, 0.14)
end

ART.watch = function(box)
	blob(box, "Strap", hex("#2A2E3A"), 0.5, 0.5, 0.24, 0.95, 0, 0.2)
	local face = blob(box, "Face", GOLD2, 0.5, 0.5, 0.52, 0.52, 0, 0.5)
	local c = Instance.new("UIAspectRatioConstraint")
	c.AspectRatio = 1
	c.Parent = face
	local dial = blob(face, "Dial", WHITE, 0.5, 0.5, 0.66, 0.66, 0, 0.5)
	blob(dial, "Hand", INK, 0.5, 0.38, 0.08, 0.38, 30, 0.5)
end

ART.bull = function(box)
	blob(box, "Base", hex("#3A2A1A"), 0.5, 0.86, 0.8, 0.14, 0, 0.3)
	blob(box, "Body", GOLD2, 0.46, 0.58, 0.6, 0.34, 0, 0.35)
	blob(box, "Head", GOLD3, 0.78, 0.44, 0.24, 0.26, 0, 0.3)
	blob(box, "HornA", GOLD1, 0.72, 0.27, 0.06, 0.2, -30, 0.5)
	blob(box, "HornB", GOLD1, 0.88, 0.27, 0.06, 0.2, 30, 0.5)
	blob(box, "LegA", GOLD3, 0.3, 0.75, 0.08, 0.16, 0, 0.3)
	blob(box, "LegB", GOLD3, 0.62, 0.75, 0.08, 0.16, 0, 0.3)
end

ART.yacht = function(box)
	blob(box, "Mast", hex("#7A4A22"), 0.5, 0.42, 0.05, 0.6, 0, 0.3)
	blob(box, "Sail", WHITE, 0.62, 0.4, 0.2, 0.46, 0, 0.12)
	blob(box, "Hull", WHITE, 0.5, 0.76, 0.86, 0.22, 0, 0.4)
	blob(box, "Stripe", hex("#1A2A66"), 0.5, 0.8, 0.7, 0.07, 0, 0.5)
end

ART.car = function(box)
	blob(box, "Cabin", hex("#2A2E3A"), 0.46, 0.48, 0.44, 0.24, 0, 0.35)
	blob(box, "Body", LOSS, 0.5, 0.62, 0.92, 0.26, 0, 0.4)
	blob(box, "WheelA", INK, 0.26, 0.77, 0.2, 0.22, 0, 0.5)
	blob(box, "WheelB", INK, 0.74, 0.77, 0.2, 0.22, 0, 0.5)
end

-- ─────────────────────────────────────────────────────────────────────
-- data
-- ─────────────────────────────────────────────────────────────────────
local function cosmetic(id: any): any
	for _, c in ipairs(Config.COSMETICS or {}) do
		if c.id == id then return c end
	end
	return nil
end

-- what a rank pays, as one or two lines for the sticker
local function rewardText(rw: any): string
	if typeof(rw) ~= "table" then return "A title" end
	local item = rw.item and cosmetic(rw.item)
	local cash = tonumber(rw.cash) or 0
	if item and cash > 0 then return ("%s + %s"):format(tostring(item.name), Format.moneyShort(cash)) end
	if item then return tostring(item.name) end
	if cash > 0 then return Format.money(cash) end
	return "A title"
end

-- ─────────────────────────────────────────────────────────────────────
-- the staff badge
-- ─────────────────────────────────────────────────────────────────────
local function buildBadge(screen: Frame): any
	local ui: any = {}

	local area = frame(screen, "BadgeArea")
	ui.area = area

	-- the lanyard strap, from the top of the screen into the badge's slot
	local strap = frame(area, "Strap", BLUE)
	place(strap, 0.5, 0, 0.02, 0.24, 0.5, 0)
	corner(strap, 4)
	edge(strap, 3)
	grad(strap, BLUE, BLUE_D)
	ui.strap = strap

	local shadow = frame(area, "Shadow", INK, 0.55)   -- OCT6 TONE: soft
	corner(shadow, 14)
	shadow.Rotation = 0   -- V8: level. A tilt turned the thin outlines into stair-steps (the owner, 10-09)
	ui.shadow = shadow

	local badge = frame(area, "Badge", WHITE, 0.03)
	corner(badge, 14)
	edge(badge, 3)
	badge.Rotation = 0   -- V8: level, crisp edges
	ui.badge = badge

	-- the punched slot the strap's clip goes through
	local slot = frame(badge, "Slot", hex("#C9D4F2"))
	place(slot, 0.5, 0.05, 0.08, 0.06, 0.5, 0)
	corner(slot, nil, 0.5)
	edge(slot, 2)
	local clip = frame(badge, "Clip", hex("#B8C0D0"))
	place(clip, 0.5, 0.0, 0.035, 0.12, 0.5, 0.5)
	corner(clip, 3)
	edge(clip, 2)

	-- the photo
	local ava = frame(badge, "Avatar", WHITE)
	place(ava, 0.025, 0.12, 0.22, 0.78)
	corner(ava, 10)
	edge(ava, 3)
	-- V8 (2026-10-09): a light ID-photo backdrop (the owner: "a kind of
	-- interesting background"), so any avatar, dark ones too, reads on it
	grad(ava, hex("#F1F4FA"), hex("#BCC8DE"))
	do
		local glow = (require(script.Parent:WaitForChild("Theme")) :: any).texture(ava, "GLOW", 0.35)
		if glow then
			glow.AnchorPoint = Vector2.new(0.5, 0.5)
			glow.Position = UDim2.fromScale(0.5, 0.42)
			glow.Size = UDim2.fromScale(1.1, 1.1)
			glow.ScaleType = Enum.ScaleType.Fit
		end
	end
	ui.ava = ava
	-- the drawn stand-in (the mock's .ava), hidden once a real picture lands
	local stand = frame(ava, "StandIn")
	stand.Size = UDim2.fromScale(1, 1)
	local sHead = frame(stand, "Head", hex("#F2C9A0"))
	place(sHead, 0.5, 0.14, 0.34, 0.27, 0.5, 0)
	corner(sHead, 6)
	edge(sHead, 3)
	local sBody = frame(stand, "Body", WHITE)
	place(sBody, 0.5, 0.48, 0.7, 0.5, 0.5, 0)
	corner(sBody, 10)
	edge(sBody, 3)
	stripes(sBody)
	ui.stand = stand

	-- the words
	local co = text(badge, "Company", "STONK STREET · STAFF", 14, BLUE_D, DISPLAY)
	co.TextXAlignment = Enum.TextXAlignment.Left
	place(co, 0.28, 0.1, 0.69, 0.12)

	local who = text(badge, "Name", "", 30, INK, DISPLAY)
	who.TextXAlignment = Enum.TextXAlignment.Left
	who.TextScaled = true
	local lim = Instance.new("UITextSizeConstraint")
	lim.MaxTextSize = 32
	lim.MinTextSize = 16
	lim.Parent = who
	place(who, 0.28, 0.22, 0.69, 0.2)
	ui.who = who

	-- OCT6 TONE: a navy chip, a thin gold hairline, gold words (was a
	-- gold-gradient cartoon button with outlined white text)
	local pill = frame(badge, "RankPill", NAVY_CHIP)
	pill.AutomaticSize = Enum.AutomaticSize.X
	place(pill, 0.28, 0.45, 0, 0.17)
	corner(pill, 6)
	edge(pill, 1.5, Color3.fromRGB(10, 16, 32))   -- V8: a navy key, white words (gold is rare)
	local _ = GOLD1
	local pillText = text(pill, "Rank", "", 19, WHITE, DISPLAY)
	pillText.AutomaticSize = Enum.AutomaticSize.X
	pillText.Size = UDim2.fromScale(0, 1)
	local pp = Instance.new("UIPadding")
	pp.PaddingLeft, pp.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	pp.Parent = pill
	ui.rank = pillText
	-- ASSET PACK (2026-10-24): the rank's tie emblem leads the words
	-- (Config.rankEmblem); a row so the pill still hugs its contents
	do
		local row = Instance.new("UIListLayout")
		row.FillDirection = Enum.FillDirection.Horizontal
		row.VerticalAlignment = Enum.VerticalAlignment.Center
		row.SortOrder = Enum.SortOrder.LayoutOrder
		row.Padding = UDim.new(0, 6)
		row.Parent = pill
		local em = Instance.new("ImageLabel")
		em.Name = "Emblem"
		em.BackgroundTransparency = 1
		em.BorderSizePixel = 0
		em.ScaleType = Enum.ScaleType.Fit
		em.Size = UDim2.fromScale(0, 0.84)
		em.LayoutOrder = 0
		em.Visible = false
		em.Parent = pill
		-- AutomaticSize ignores an aspect constraint's width (measured: the
		-- words ran 13 px out of the pill), so the square is set in logical
		-- px from the pill's real height and the canvas's UIScale
		local function fit()
			local s = 1
			local cur: Instance? = pill
			while cur do
				for _, ch in ipairs(cur:GetChildren()) do
					if ch:IsA("UIScale") then s *= ch.Scale end
				end
				cur = cur.Parent
			end
			local side = math.floor(pill.AbsoluteSize.Y * 0.84 / math.max(s, 0.05) + 0.5)
			em.Size = UDim2.new(0, side, 0.84, 0)
		end
		pill:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
		pillText.LayoutOrder = 1
		ui.emblem = em
	end

	local nextLine = text(badge, "Next", "", 15, INK, BODY)
	nextLine.TextXAlignment = Enum.TextXAlignment.Left
	nextLine.TextScaled = true
	local lim2 = Instance.new("UITextSizeConstraint")
	lim2.MaxTextSize = 15
	lim2.MinTextSize = 13 -- OCT6 POLISH: 12 was 13.3 px at 1393x841, under the 14 px floor
	lim2.Parent = nextLine
	place(nextLine, 0.28, 0.65, 0.69, 0.12)
	ui.next = nextLine

	local bar = frame(badge, "Progress", hex("#E3E8F5"))
	place(bar, 0.28, 0.8, 0.67, 0.11)
	corner(bar, nil, 0.5)
	edge(bar, 3)
	local fill = frame(bar, "Fill", WHITE)
	place(fill, 0, 0, 0, 1)
	corner(fill, nil, 0.5)
	grad(fill, DEEP_GREEN, DEEP_GREEN_D)   -- OCT6 TONE: a deep green, not candy
	ui.fill = fill

	return ui
end

-- ─────────────────────────────────────────────────────────────────────
-- the avatar: a ViewportFrame of the character as dressed now, else the
-- avatar-bust thumbnail, else the drawn stand-in stays
-- ─────────────────────────────────────────────────────────────────────
local STRIP = { "BaseScript", "Sound", "BillboardGui", "SurfaceGui", "ProximityPrompt",
	"ParticleEmitter", "Beam", "Trail", "ForceField", "Fire", "Smoke", "Sparkles", "ClickDetector" }

local function cloneCharacter(): Model?
	local char = player.Character
	if not char or not char:FindFirstChild("Head") then return nil end
	local was = char.Archivable
	char.Archivable = true
	local ok, c = pcall(function() return char:Clone() end)
	char.Archivable = was
	if not ok or not c then return nil end
	local model = c :: Model
	for _, d in ipairs(model:GetDescendants()) do
		for _, cls in ipairs(STRIP) do
			if d:IsA(cls) then d:Destroy(); break end
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	return model
end

local function refreshAvatar(ui: any)
	local ava = ui.ava
	if ui.vpf then ui.vpf:Destroy(); ui.vpf = nil end
	local model = cloneCharacter()
	local head = model and model:FindFirstChild("Head")
	if model and head and head:IsA("BasePart") then
		--[[
			OCT6 POLISH: the photo read nearly black. The light was set to
			travel toward -Z, i.e. it lit the character's BACK (the camera
			is in front, on -Z, looking at the face), so the face only ever
			got the ambient term. The key light now comes from over the
			camera's shoulder (travelling +Z, slightly down and across),
			white and full, with a bright neutral ambient so the shadow
			side still reads. Config.MENU_POLISH.BADGE_LIGHT can retune it.
		]]
		local L = ((Config.MENU_POLISH or {}).BADGE_LIGHT) or {}
		local vpf = Instance.new("ViewportFrame")
		vpf.Name = "Viewport"
		vpf.BackgroundTransparency = 1
		vpf.ImageColor3 = Color3.new(1, 1, 1)
		vpf.Ambient = if typeof(L.AMBIENT) == "Color3" then L.AMBIENT else Color3.fromRGB(232, 232, 238)
		vpf.LightColor = if typeof(L.COLOR) == "Color3" then L.COLOR else Color3.fromRGB(255, 252, 244)
		vpf.LightDirection = if typeof(L.DIRECTION) == "Vector3" then L.DIRECTION else Vector3.new(-0.35, -0.55, 1)
		place(vpf, 0, 0, 1, 1)
		corner(vpf, 8)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.Parent = vpf
		vpf.CurrentCamera = cam
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then model.PrimaryPart = root end
		pcall(function() model:PivotTo(CFrame.new()) end)
		model.Parent = vpf
		--[[
			V8 (2026-10-09): frame the BUST from its real bounds, centred.
			The old camera sat at a fixed offset from the head, so a wide
			hat, hair or collar pushed the person off to one side. Now: the
			box of the head, the upper torso and every accessory above the
			waist; the camera straight in front (a slight 3/4 turn), backed
			off until that box fits the photo's aspect with a margin.
		]]
		local h = head :: BasePart
		local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
		local waistY = if torso and torso:IsA("BasePart") then torso.Position.Y - torso.Size.Y * 0.5 else h.Position.Y - 2.2
		local lo, hi = h.Position - h.Size / 2, h.Position + h.Size / 2
		local function grow(p: BasePart)
			local cf, half = p.CFrame, p.Size / 2
			for _, sx in ipairs({ -1, 1 }) do
				for _, sy in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local c = (cf * CFrame.new(half.X * sx, half.Y * sy, half.Z * sz)).Position
						if c.Y >= waistY then
							lo, hi = lo:Min(c), hi:Max(c)
						end
					end
				end
			end
		end
		if torso and torso:IsA("BasePart") then grow(torso) end
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.9 and d:FindFirstAncestorOfClass("Accessory")
				and d.Position.Y > waistY then
				grow(d)
			end
		end
		-- keep the face in the upper part of the photo: never frame much
		-- lower than the waist, never centre below the chin
		local centre = (lo + hi) / 2
		centre = Vector3.new(h.Position.X, math.max(centre.Y, h.Position.Y - h.Size.Y * 1.6), centre.Z)
		local size = hi - lo
		local aspect = math.max(ava.AbsoluteSize.X, 1) / math.max(ava.AbsoluteSize.Y, 1)
		if aspect < 0.3 or aspect > 3 then aspect = 0.8 end
		local t = math.tan(math.rad(cam.FieldOfView / 2))
		local need = math.max(size.Y / 2, (size.X / 2) / aspect) / t
		local dist = need * 1.12 + size.Z / 2
		local dir = Vector3.new(math.sin(math.rad(10)), math.sin(math.rad(4)), -1).Unit
		cam.CFrame = CFrame.lookAt(centre + dir * dist, centre)
		vpf.Parent = ava
		ui.vpf = vpf
		ui.stand.Visible = false
		return
	end
	-- no character here (or a bare rig): the thumbnail, once
	if ui.thumb then
		ui.stand.Visible = false
		ui.thumb.Visible = true
		return
	end
	task.spawn(function()
		local ok, url = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.AvatarBust, Enum.ThumbnailSize.Size420x420)
		end)
		if not ok or typeof(url) ~= "string" or url == "" or not ava.Parent then return end
		local img = Instance.new("ImageLabel")
		img.Name = "Thumb"
		img.BackgroundTransparency = 1
		img.Image = url
		img.ScaleType = Enum.ScaleType.Crop
		place(img, 0, 0, 1, 1)
		corner(img, 8)
		img.Parent = ava
		ui.thumb = img
		if not ui.vpf then ui.stand.Visible = false end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- the reward strip
-- ─────────────────────────────────────────────────────────────────────
local function lockIcon(parent: Instance): Frame
	local f = frame(parent, "Lock")
	place(f, 0.9, 0.08, 0.2, 0.17, 0.5, 0.5)
	local shackle = frame(f, "Shackle")
	place(shackle, 0.5, 0.05, 0.56, 0.6, 0.5, 0)
	corner(shackle, nil, 0.5)
	edge(shackle, 3)
	local body = frame(f, "Body", GOLD2)
	place(body, 0.5, 0.42, 1, 0.58, 0.5, 0)
	corner(body, 3)
	edge(body, 3)
	return f
end

local function tickIcon(parent: Instance): Frame
	local f = frame(parent, "Tick", CASH)
	place(f, 0.9, 0.08, 0.24, 0.2, 0.5, 0.5)
	corner(f, nil, 0.5)
	edge(f, 3)
	local c = Instance.new("UIAspectRatioConstraint")
	c.AspectRatio = 1
	c.Parent = f
	local t = text(f, "Mark", "✓", 16, WHITE, Font.fromEnum(Enum.Font.GothamBlack), 1.5)
	t.Size = UDim2.fromScale(1, 1)
	-- OCT6 POLISH: the owner's green tick (Config.UI_ICONS.CHECK) over the drawn one
	local icons = Config.UI_ICONS or {}
	if typeof(icons.CHECK) == "string" and icons.CHECK ~= "" then
		f.BackgroundTransparency = 1
		t.Visible = false
		local st = f:FindFirstChildOfClass("UIStroke")
		if st then st.Enabled = false end
		local img = Instance.new("ImageLabel")
		img.Name = "CheckIcon"
		img.BackgroundTransparency = 1
		img.Image = icons.CHECK
		img.ScaleType = Enum.ScaleType.Fit
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromScale(1.25, 1.25)
		img.Parent = f
	end
	return f
end

--[[
	V8 MENU (2026-10-09): the reward strip is made of the SHOP's card B
	(ShopKit.card, layout "tall"). The owner: the old strip's thick black
	outlines turned to jagged steps at their tilt, the CLAIM buttons came out
	empty (a gradient on a TextButton tints its own words), and "in the shop
	you figured out the angles really well". So: the same sticker, the same
	small alternating tilt, the same price key reading Claim / Claimed /
	Locked, the rank as the card's eyebrow, and the whole card faded while
	locked. The rank you are on gets a light-blue rim.
]]
local ShopKit = require(script.Parent:WaitForChild("ShopKit")) :: any
local RANK_PLATE: { [string]: string } = {
	INTERN = "GREEN", ANALYST = "BLUE", ASSOCIATE = "GOLD", VP = "PURPLE",
	DIRECTOR = "PINK", MD = "BLUE", PARTNER = "GOLD",
}

local function buildStrip(screen: Frame, onClaim: (string, any) -> ()): any
	local ui: any = { slots = {} }

	local strip = Instance.new("ScrollingFrame")
	strip.Name = "RewardStrip"
	strip.BackgroundTransparency = 1
	strip.BorderSizePixel = 0
	strip.ScrollingDirection = Enum.ScrollingDirection.X
	strip.ScrollBarThickness = 4
	strip.ScrollBarImageColor3 = Color3.fromRGB(159, 210, 255)
	strip.ScrollBarImageTransparency = 0.5
	strip.AutomaticCanvasSize = Enum.AutomaticSize.None
	strip.CanvasSize = UDim2.fromScale(1, 0)
	strip.ClipsDescendants = false
	strip.Parent = screen
	ui.strip = strip

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0.012, 0)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = strip

	local ranks = Config.CAREER_RANKS or {}
	local rewards = Config.CAREER_REWARDS or {}
	local n = math.max(#ranks, 1)
	for i, r in ipairs(ranks) do
		local rw = rewards[r.id]
		local slot = frame(strip, "Rank_" .. r.id)
		slot.LayoutOrder = i
		slot.Size = UDim2.fromScale((1 - 0.012 * (n + 1)) / n, 1)

		local s: any = { id = r.id, name = r.name, slot = slot, busy = false }
		local itemId = tostring(rw and rw.item or "CAREER_CASH")
		local cardB, set = ShopKit.card(slot, {
			layout = "tall",
			id = itemId,
			title = rewardText(rw),
			eyebrow = tostring(r.id),   -- the short rank word (VP, MD) fits a narrow card
			kind = (cosmetic(itemId) or {}).kind,
			currency = "CASH",
			value = "Claim",
			state = "LOCKED",
			plate = RANK_PLATE[r.id] or "BLUE",
			onClick = function()
				if s.status == "ready" then onClaim(r.id, s) end
			end,
		})
		cardB.LayoutOrder = i   -- the tilt alternates with it, as in the shop
		-- the card is as tall as the slot (the shop's grid gives it a cell)
		cardB.AnchorPoint = Vector2.new(0.5, 0.5)
		cardB.Position = UDim2.fromScale(0.5, 0.5)
		cardB.Size = UDim2.fromScale(1, 1)
		s.card, s.set = cardB, set
		s.sticker = cardB:FindFirstChild("Sticker")

		-- "you are here": a light-blue rim on the sticker of the rank you hold
		if s.sticker then
			local ring = Instance.new("UIStroke")
			ring.Name = "Current"
			ring.Color = Color3.fromRGB(159, 210, 255)
			ring.Thickness = 3
			ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			ring.Enabled = false
			ring.Parent = s.sticker
			s.ring = ring
		end
		-- ASSET PACK (2026-10-24): the rank's tie emblem, pinned top-left on
		-- the card's plate; faded with the card while the rank is locked
		local plate = s.sticker and s.sticker:FindFirstChild("Plate")
		local img = if Config.rankEmblem then Config.rankEmblem(r.id) else ""
		if plate and plate:IsA("GuiObject") and img ~= "" then
			local em = Instance.new("ImageLabel")
			em.Name = "RankEmblem"
			em.BackgroundTransparency = 1
			em.BorderSizePixel = 0
			em.ScaleType = Enum.ScaleType.Fit
			em.Image = img
			em.Position = UDim2.fromScale(0.04, 0.025)
			em.Size = UDim2.fromScale(0.3, 0)
			em.ZIndex = plate.ZIndex + 6
			em.Parent = plate
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.AspectType = Enum.AspectType.ScaleWithParentSize
			ar.DominantAxis = Enum.DominantAxis.Width
			ar.Parent = em
			s.emblem = em
		end
		ui.slots[i] = s
	end
	return ui
end

local function paintSlot(s: any, status: string, current: boolean)
	s.status = status
	if s.busy then return end
	local state = if status == "ready" then "CLAIM" elseif status == "claimed" then "CLAIMED" else "LOCKED"
	s.set(nil, state, status == "locked")
	if s.ring then s.ring.Enabled = current or status == "ready" end
	if s.emblem then s.emblem.ImageTransparency = if status == "locked" then 0.45 else 0 end -- ASSET PACK (2026-10-24)
end

-- ─────────────────────────────────────────────────────────────────────
-- paint
-- ─────────────────────────────────────────────────────────────────────
local function paint(state: any, view: any)
	if typeof(view) ~= "table" or view.loaded ~= true then return end
	local badge, strip = state.badge, state.strip
	local stats = typeof(view.stats) == "table" and view.stats or {}
	local st = typeof(view.retention) == "table" and view.retention or Rules.defaultState()
	local ranks = Config.CAREER_RANKS or {}
	local rewards = Config.CAREER_REWARDS or {}
	local idx, rank, nextRank = Rules.rankFor(ranks, stats)

	badge.who.Text = Names.upperForUser(player.Name)
	badge.rank.Text = string.upper(rank and rank.name or "Intern")
	if badge.emblem then -- ASSET PACK (2026-10-24)
		local img = if Config.rankEmblem then Config.rankEmblem(rank and rank.id or "INTERN") else ""
		badge.emblem.Image = img
		badge.emblem.Visible = img ~= ""
	end
	local days = math.floor(tonumber(stats.daysSurvived) or 0)
	local cash = math.floor(tonumber(stats.lifetimeCash) or 0)
	local frac = 1
	if nextRank then
		local nd, nc = tonumber(nextRank.days) or 0, tonumber(nextRank.cash) or 0
		badge.next.Text = ("Next: %s · %d of %d days · %s of %s"):format(
			tostring(nextRank.name), math.min(days, nd), nd, Format.money(math.min(cash, nc)), Format.money(nc))
		local fd = if nd > 0 then days / nd else 1
		local fc = if nc > 0 then cash / nc else 1
		frac = math.clamp(math.min(fd, fc), 0, 1)
	else
		badge.next.Text = "Top of the ladder. There is only the yacht."
	end
	badge.fill.Size = UDim2.fromScale(frac, 1)
	badge.fill.Visible = frac > 0.001

	for i, s in ipairs(strip.slots) do
		local status = Rules.careerStatus(st, ranks, rewards, stats, s.id)
		paintSlot(s, status, i == idx)
	end
end

-- ─────────────────────────────────────────────────────────────────────
function MenuCareer.install(menu: any)
	if typeof(Config.CAREER_RANKS) ~= "table" then
		warn("[MenuCareer] Config.CAREER_RANKS is missing; no CAREER screen")
		return
	end
	local body = menu.body
	if not body then
		warn("[MenuCareer] menu.body is missing; no CAREER screen")
		return
	end

	local screen = frame(body, "CAREER")
	screen.Size = UDim2.fromScale(1, 1)
	screen.Visible = false
	menu.screens.CAREER = screen

	local state: any = {}
	local busy = false
	local function onClaim(rankId: string, s: any)
		if busy then return end
		busy = true
		s.busy = true
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.fn("PartyQuery"):InvokeServer({ action = "profile.careerClaim", rank = rankId })
			end)
			s.busy = false
			if ok and typeof(res) == "table" and res.ok then
				pcall(Sfx.play, "PURCHASE")
				local pop = s.sticker and s.sticker:FindFirstChild("Pop")
				if pop and pop:IsA("UIScale") then
					pop.Scale = 1.12
					TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
				menu:setStatus(tostring(res.message or "Claimed."), "good")
			elseif ok and typeof(res) == "table" then
				menu:setStatus(tostring(res.message or "That did not go through."), "warn")
			else
				menu:setStatus("The claim did not reach the office. Try again.", "warn")
			end
			-- the server's sync repaints; paint now too in case it was refused
			if menu.profile then pcall(paint, state, menu.profile) end
			busy = false
		end)
	end

	state.badge = buildBadge(screen)
	state.strip = buildStrip(screen, onClaim)

	-- wide: the badge in the top 58%, the strip under it.
	-- narrow: the badge goes nearly full width and the strip scrolls.
	--[[
		PHONE (2026-10-11, seen in Studio): everything here is sized in Scale
		of the body, and a phone's body is ~230 logical tall, so the badge
		came out 30 px high with its lines printed over each other and the
		stickers squashed to slivers. On a compact menu the badge and the
		strip move into a vertical scroller onto a page of a fixed height,
		so they keep their desktop proportions and the page scrolls. Off
		compact they go straight back onto the screen: the desktop layout is
		the same instances in the same place.
	]]
	local PHONE_PAGE_H = 420
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "PhoneScroll"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Color3.fromRGB(159, 210, 255)
	scroll.ScrollBarImageTransparency = 0.5
	scroll.CanvasSize = UDim2.fromOffset(0, PHONE_PAGE_H)
	scroll.Visible = false
	scroll.Parent = screen
	local page = frame(scroll, "Page")
	page.Size = UDim2.new(1, 0, 0, PHONE_PAGE_H)

	table.insert(menu._responsive, function(narrow: boolean)
		local b = state.badge
		local host = if menu.compact then page else screen
		if b.area.Parent ~= host then b.area.Parent = host end
		if state.strip.strip.Parent ~= host then state.strip.strip.Parent = host end
		scroll.Visible = menu.compact == true
		place(b.area, 0, 0, 1, 0.56)
		local bw = if narrow then 0.94 else 0.66
		place(b.badge, 0.5, 0.2, bw, 0.76, 0.5, 0)
		place(b.shadow, 0.5 + 0.003, 0.2 + 0.01, bw, 0.76, 0.5, 0)   -- OCT6 TONE: a short drop
		place(b.strap, 0.5, 0, 0.02, 0.25, 0.5, 0)
		place(state.strip.strip, 0, 0.58, 1, 0.42)
		state.strip.strip.CanvasSize = UDim2.fromScale(if narrow then 1.6 else 1, 0)
	end)

	-- paint on every profile sync, after whatever painted before
	local origSetProfile = menu.setProfile
	menu.setProfile = function(self: any, view: any)
		origSetProfile(self, view)
		local ok, err = pcall(paint, state, view)
		if not ok then warn("[MenuCareer] paint: " .. tostring(err)) end
	end
	-- and on arrival: the avatar is re-shot each time (the outfit may change)
	local origShow = menu.show
	menu.show = function(self: any, name: string)
		origShow(self, name)
		if name == "CAREER" then
			pcall(refreshAvatar, state.badge)
			if self.profile then pcall(paint, state, self.profile) end
		end
	end

	if menu.canvasW and menu._relayout then
		menu:_relayout(menu.canvasW, menu.canvasH)
	end
	if menu.profile then pcall(paint, state, menu.profile) end
end

return MenuCareer
