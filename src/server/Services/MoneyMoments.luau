--!nonstrict
--[[
	MoneyMoments — M1 (2026-10-05). The things people buy that the whole
	floor sees (docs/MONETIZATION_PLAN_2026-10.md §4 #1, #3, #5), the bell
	stand, and the one-time first-purchase card (§5 Q6).

	  PROD_RAIN  MAKE IT RAIN (price: Config). SECONDS of notes falling from the
	             ceiling over every desk, each with the buyer's avatar
	             headshot (the money gun's notes and Gold Flex's face code,
	             client/Interact.client.luau, FX.MONEY_RAIN). The cash
	             register (SOUND_USE.MONEY_RAIN), global. PA banner.
	  PROD_BAND  THE BAND (price: Config). SetPieces:chimpBand — the chimp band's
	             props, route and lift — with the buyer on the banner.
	             Trading is never frozen (NOISE_COPS freezes; this is not it).
	  PROD_BELL  RING THE BELL (price: Config). The brass bell by the lift (built FROM
	             CODE at boot, like CornerDesk, so an unsaved place cannot
	             lose it) rocks, everyone hears it (SOUND_USE.MONEY_BELL),
	             the banner names the buyer. The cheap first purchase.

	── THE QUEUE (MoneyRules.canStart) ─────────────────────────────────
	One moment at a time per server. A purchase is GRANTED at once (the
	receipt flow in Purchases is untouched: a product handler that returns
	true) and queued; the buyer is told how many are ahead. A moment starts
	only when nothing is running, GAP seconds after the last rain / band
	(BELL_GAP after a bell), and never in the last BELL_GUARD seconds before
	a trading day's bell (plus its own length). Moments are props: no price,
	Bank, Heat, quota, event or call odds move, and nothing is random.
	A handler returns false (NotProcessedYet, nothing taken) only when this
	server cannot deliver at all (no set pieces for the band, no stand).

	── THE FIRST-PURCHASE CARD ─────────────────────────────────────────
	In the SHOP phase (which only follows a survived day), Config.FIRST_OFFER
	.DELAY seconds in, a player who owns no pass, has bought nothing, and
	whose profile's settings.offerSeen is 0 is sent one card (PurchaseUpdate
	{ kind = "offer" }). offerSeen is set to 1 when it is sent and on any
	purchase, so it never comes back. No timer; the client's card closes.

	── WIRED BY MAIN (one guarded block, late) ─────────────────────────
	    local mm = MoneyMoments.new({ purchases, save, round, setPieces, interactables, mechanics })
	    mm:start()
	    mm:registerDevActions(devPanel)
	Everything comes in through deps; Dev/Tests/Monetization builds one over
	fakes and never calls start().
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MoneyRules = require(Shared:WaitForChild("MoneyRules"))
-- BLENDER 17 (2026-10-16): the bell stand's mesh skin (tidyStand); nil = Parts
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

local MM = (Config :: any).MONEY_MOMENTS or {}
local OFFER = (Config :: any).FIRST_OFFER or {}

local KIND_OF_SKU = { PROD_RAIN = "RAIN", PROD_BAND = "BAND", PROD_BELL = "BELL" }
local SKU_OF_KIND = { RAIN = "PROD_RAIN", BAND = "PROD_BAND", BELL = "PROD_BELL" }

-- 2026-10-11: brass, not gold. The bell was (196, 150, 62) in Foil, which
-- read as the same gold as the bull's trim nearby; brass is warmer and
-- darker, and Metal instead of Foil takes the mirror shine off it.
local BRASS = Color3.fromRGB(170, 118, 46)
local BRASS_DARK = Color3.fromRGB(116, 80, 30)
local NAVY = Color3.fromRGB(10, 18, 34)
local WOOD = Color3.fromRGB(56, 34, 22)
local GOLD = Color3.fromRGB(236, 186, 48)
local WHITE = Color3.fromRGB(255, 255, 255)

local MoneyMoments = {}
MoneyMoments.__index = MoneyMoments
MoneyMoments.KIND_OF_SKU = KIND_OF_SKU

local function num(v: any, d: number): number
	local n = tonumber(v)
	return if n and n == n then n else d
end

local function displayOf(plr: any): string
	local d = ""
	pcall(function()
		local Names = require(Shared:WaitForChild("Names"))
		d = Names.of(plr)
	end)
	if d == "" then d = tostring(plr.DisplayName ~= "" and plr.DisplayName or plr.Name) end
	return string.upper(d)
end

export type Deps = {
	purchases: any,
	save: any?,
	round: any?,
	setPieces: any?,
	interactables: any?,
	mechanics: any?,
	-- tests: fakes for every side effect
	clock: (() -> number)?,
	banner: ((any) -> ())?,
	fx: ((string, any) -> ())?,
	sound: ((string, any?) -> ())?,
	isStudio: (() -> boolean)?,
	players: (() -> { any })?,
}

function MoneyMoments.new(deps: Deps)
	local self = setmetatable({}, MoneyMoments)
	self.purchases = deps.purchases
	self.save = deps.save
	self.round = deps.round
	self.setPieces = deps.setPieces
	self.interactables = deps.interactables
	self.mechanics = deps.mechanics
	self.clock = deps.clock or os.clock
	self.isStudio = deps.isStudio or function() return RunService:IsStudio() end
	self.playersFn = deps.players or function() return Players:GetPlayers() end
	self.bannerFn = deps.banner or function(p: any)
		local R = require(Shared:WaitForChild("Remotes"))
		R.get("StuntEvent"):FireAllClients(p)
	end
	self.fxFn = deps.fx or function(name: string, payload: any)
		local it = self.interactables
		if it and it._fire then
			it:_fire(name, payload)
		else
			payload.fx = name
			local R = require(Shared:WaitForChild("Remotes"))
			R.get("InteractEffect"):FireAllClients(payload)
		end
	end
	self.soundFn = deps.sound or function(key: string, opts: any?)
		pcall(function()
			local SB = require(Shared:WaitForChild("SoundBank"))
			SB.playUse(key, nil, opts)
		end)
	end

	self.queue = {} :: { any }      -- { kind, userId, name, display, at }
	self.current = nil :: any        -- { kind, endsAt, item, band? }
	self.readyAt = -math.huge
	self.played = {} :: { any }      -- the last few that ran, for describe / tests
	self.bought = {} :: { [number]: boolean }   -- userId -> bought something this session
	self.offered = {} :: { [number]: boolean }  -- userId -> offer sent this session
	self.stand = nil :: Model?
	self.started = false
	return self
end

-- ─────────────────────────────────────────────────────────────────────
-- the queue
-- ─────────────────────────────────────────────────────────────────────
function MoneyMoments:duration(kind: string): number
	if kind == "RAIN" then return num((MM.RAIN or {}).SECONDS, 20) end
	if kind == "BAND" then return num((MM.BAND or {}).SECONDS, 25) end
	return 3
end

-- How many are ahead of a purchase made now.
function MoneyMoments:waiting(): number
	return #self.queue + (if self.current then 1 else 0)
end

function MoneyMoments:_publish()
	pcall(function() workspace:SetAttribute("BSMomentQueue", self:waiting()) end)
end

-- Queue a moment for this buyer. Returns how many are ahead of it.
function MoneyMoments:enqueue(kind: string, plr: any): number
	local ahead = self:waiting()
	table.insert(self.queue, {
		kind = kind,
		userId = tonumber(plr.UserId) or 0,
		name = tostring(plr.Name),
		display = displayOf(plr),
		at = self.clock(),
	})
	self:_publish()
	return ahead
end

function MoneyMoments:_bandBusy(): boolean
	local sp = self.setPieces
	local b = sp and sp.band
	return b ~= nil and b.done ~= true
end

function MoneyMoments:_startState(kind: string): any
	local r = self.round
	local trading = false
	local left = math.huge
	if r then
		local ok, isT = pcall(function() return r:isTrading() end)
		trading = ok and isT == true
		left = num(r.timeLeft, math.huge)
	end
	return {
		busy = self.current ~= nil,
		now = self.clock(),
		readyAt = self.readyAt,
		trading = trading,
		timeLeft = left,
		guard = num(MM.BELL_GUARD, 15),
		need = self:duration(kind),
	}
end

--[[
	One tick of the queue: finish what has run its course, then start the
	next if the rules allow. Called every QUEUE_TICK seconds by start(); the
	tests call it with a fake clock.
]]
function MoneyMoments:step()
	local now = self.clock()
	local cur = self.current
	if cur and now >= cur.endsAt then
		-- the band keeps the floor until it is back in the lift (30 s at most more)
		if not (cur.kind == "BAND" and self:_bandBusy() and now < cur.endsAt + 30) then
			self.current = nil
			-- the gap runs from when it ended (the band: when it was back in the lift)
			local ended = if cur.kind == "BAND" then now else cur.endsAt
			self.readyAt = ended + MoneyRules.gapAfter(cur.kind, MM)
			self:_publish()
		end
	end
	local nxt = self.queue[1]
	if not nxt then return end
	if nxt.kind == "BAND" and self:_bandBusy() then return end   -- a fortune band is out: wait for it
	local ok = MoneyRules.canStart(self:_startState(nxt.kind))
	if not ok then return end
	table.remove(self.queue, 1)
	self:_run(nxt)
end

function MoneyMoments:_run(item: any)
	local now = self.clock()
	self.current = { kind = item.kind, endsAt = now + self:duration(item.kind), item = item }
	table.insert(self.played, { kind = item.kind, name = item.name, at = now })
	if #self.played > 20 then table.remove(self.played, 1) end
	self:_publish()
	local line = (MM.LINES or {})[item.kind] or {}
	self.bannerFn({
		kind = "banner",
		kicker = tostring(line.kicker or item.kind),
		by = (tostring(line.by or "{name}"):gsub("{name}", item.display)),
		text = tostring(line.text or ""),
		who = item.name, display = item.display, hold = 6,
	})
	local ok, err = pcall(function()
		if item.kind == "RAIN" then
			self:_rain(item)
		elseif item.kind == "BAND" then
			self:_band(item)
		elseif item.kind == "BELL" then
			self:_ring(item)
		end
	end)
	if not ok then warn(("[MoneyMoments] %s for %s errored: %s"):format(item.kind, item.name, tostring(err))) end
end

-- ─────────────────────────────────────────────────────────────────────
-- MAKE IT RAIN
-- ─────────────────────────────────────────────────────────────────────

-- Where notes start over each desk: above the desk top, under the ceiling.
function MoneyMoments:rainPoints(): { Vector3 }
	local R = MM.RAIN or {}
	local height = num(R.HEIGHT, 9)
	local out = {}
	local corner = tostring(((Config :: any).PASSES or {}).CORNER_DESK or "")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local chars = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(chars, p.Character) end
	end
	params.FilterDescendantsInstances = chars
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and (d.Name:match("^TraderStation_") or (corner ~= "" and d.Name == corner)) then
			local top = d:FindFirstChild("DSK_Top", true) or d:FindFirstChild("FBD_Top", true)
			local cf, size
			if top and top:IsA("BasePart") then
				cf, size = top.CFrame, top.Size
			else
				cf, size = d:GetBoundingBox()
			end
			local topY = cf.Position.Y + size.Y / 2
			local base = Vector3.new(cf.Position.X, topY + 0.5, cf.Position.Z)
			-- the ceiling, measured: notes start under it, never inside it
			local hit = workspace:Raycast(base, Vector3.new(0, height + 2, 0), params)
			local y = base.Y + height
			if hit then y = math.min(y, hit.Position.Y - 0.6) end
			table.insert(out, Vector3.new(base.X, y, base.Z))
		end
	end
	return out
end

function MoneyMoments:_rain(item: any)
	local R = MM.RAIN or {}
	local every = math.max(num(R.EVERY, 0.5), 0.1)
	local seconds = num(R.SECONDS, 20)
	local per = math.clamp(math.floor(num(R.PER_DESK, 1)), 1, 4)
	local spread = num(R.SPREAD, 2.6)
	local spots = self:rainPoints()
	self.soundFn("MONEY_RAIN", { volume = num(R.VOLUME, 1) })
	if #spots == 0 then return end
	local rng = Random.new()
	task.spawn(function()
		local t0 = self.clock()
		while self.clock() - t0 < seconds do
			local pts = {}
			for _, s in ipairs(spots) do
				for _ = 1, per do
					table.insert(pts, s + Vector3.new(rng:NextNumber(-spread, spread), rng:NextNumber(-0.4, 0.4),
						rng:NextNumber(-spread, spread)))
				end
			end
			local it = self.interactables
			if it and it._billsAuthorised then pcall(function() it:_billsAuthorised(#pts) end) end
			self.fxFn("MONEY_RAIN", {
				pts = pts, face = item.userId,
				fall = num(R.FALL, 3.5), life = num(R.LIFE, 7),
			})
			task.wait(every)
		end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- THE BAND
-- ─────────────────────────────────────────────────────────────────────
function MoneyMoments:_band(_item: any)
	local sp = self.setPieces
	if not (sp and sp.chimpBand) then return end
	sp:chimpBand(num((MM.BAND or {}).SECONDS, 25))
end

-- ─────────────────────────────────────────────────────────────────────
-- RING THE BELL: the stand, built from code
-- ─────────────────────────────────────────────────────────────────────
local function bpart(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3,
	mat: Enum.Material?, collide: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end

--[[
	Where the stand goes: STAND_FROM_LIFT studs out of the lift mouth and
	SIDE studs to one side, the first spot of a few where a 3 x 6 x 3 box
	above the floor is empty (GetPartBoundsInBox, measured at boot, the way
	CornerDesk's spot was). Returns (CFrame facing the floor's middle, why).
]]
function MoneyMoments.standSpot(): (CFrame?, string)
	local B = MM.BELL or {}
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local elv = furn and furn:FindFirstChild("ELV_Elevator")
	local l = elv and elv:FindFirstChild("ELV_DoorL", true)
	local r = elv and elv:FindFirstChild("ELV_DoorR", true)
	local mid
	if l and r and l:IsA("BasePart") and r:IsA("BasePart") then
		mid = l.Position:Lerp(r.Position, 0.5)
	else
		mid = Vector3.new(0.69, 3, 47.0)   -- SetPieces' measured fallback
	end
	-- out of the lift onto the floor is -Z (SetPieces: liftOut = mid - Z * STEP_OUT)
	local out = Vector3.new(0, 0, -1)
	local side = out:Cross(Vector3.yAxis).Unit
	local from = num(B.STAND_FROM_LIFT, 7)
	local s = num(B.SIDE, 7)
	local tries = {
		mid + out * from + side * s, mid + out * from - side * s,
		mid + out * (from + 3) + side * (s + 2), mid + out * (from + 3) - side * (s + 2),
		mid + out * (from - 2) + side * (s + 3), mid + out * (from - 2) - side * (s + 3),
	}
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ignore, p.Character) end
	end
	params.FilterDescendantsInstances = ignore
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = ignore
	for _, at in ipairs(tries) do
		local hit = workspace:Raycast(Vector3.new(at.X, at.Y + 6, at.Z), Vector3.new(0, -20, 0), params)
		if hit then
			local floorY = hit.Position.Y
			local box = CFrame.new(at.X, floorY + 3.2, at.Z)
			local parts = workspace:GetPartBoundsInBox(box, Vector3.new(3, 6, 3), op)
			local blocked = false
			for _, p in ipairs(parts) do
				if p.CanCollide and p.Transparency < 0.95 then blocked = true break end
			end
			if not blocked then
				local centre = Vector3.new(mid.X, floorY, mid.Z) + out * 20
				local pos = Vector3.new(at.X, floorY, at.Z)
				return CFrame.lookAt(pos, Vector3.new(centre.X, floorY, centre.Z)), "free"
			end
		end
	end
	return nil, "no free spot by the lift"
end

--[[
	The stand: a navy plinth with a brass plaque, a brass post and crossbar,
	and the bell (BEL_Swing) hung from it, which rocks when rung. Built from
	Parts (a Blender bell is a TODO in ISSUES). Everything is BEL_*, and
	nothing is called DSK_ / CHR_ so no other system picks it up. Returns
	(model, report).

	2026-10-11, the owner: "you can just walk through it" and "overlapping
	studs" on the holder. So:
	  * the plinth, its trim, the post and the arm collide (tidyStand); the
	    swinging bell and its clapper never do, so a ring cannot shove
	    anybody. Applied to a stand already in the place too.
	  * no two faces share a plane any more. The arm was 0.30 deep against
	    the post's 0.32 (faces 0.01 apart: they shimmered) and BEL_Hinge,
	    also 0.30 deep, sat flush with both of the arm's faces (z = +-0.15,
	    the same planes: z-fighting). The arm is 0.22 deep now (+-0.11:
	    0.05 inside the post, 0.04 inside the hinge) and 0.24 tall, its top
	    at 6.37, clear of the post's 6.40.
	  * the plaque is taller (0.86) so its line can say what the bell is
	    for (Config.MONEY_MOMENTS.BELL.PLAQUE) on two lines; it still ends
	    at 1.03, under the trim (1.16).
]]
function MoneyMoments.buildStand(at: CFrame?): (Model?, string)
	local B = MM.BELL or {}
	local name = tostring(B.NAME or "BEL_BellStand")
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	local furn = map and map:FindFirstChild("Furnishings")
	local parent = furn or workspace
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Model") then return existing, "already in the place" end
	local why = "given"
	if not at then
		at, why = MoneyMoments.standSpot()
		if not at then return nil, why end
	end
	local D = at :: CFrame
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("BSBuiltBy", "Services/MoneyMoments (M1 2026-10-05)")
	bpart(m, "BEL_Plinth", Vector3.new(2.6, 1.2, 2.6), D * CFrame.new(0, 0.6, 0), NAVY, Enum.Material.SmoothPlastic, true)
	bpart(m, "BEL_PlinthTrim", Vector3.new(2.7, 0.12, 2.7), D * CFrame.new(0, 1.22, 0), BRASS, Enum.Material.Metal)
	-- the plaque on the front (facing the floor, -Z of D)
	local plaque = bpart(m, "BEL_Plaque", Vector3.new(2.1, 0.86, 0.06), D * CFrame.new(0, 0.6, -1.33), NAVY)
	local g = Instance.new("SurfaceGui")
	g.Name = "BEL_Engraving"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 80
	g.LightInfluence = 0.4
	g.Parent = plaque
	local t = Instance.new("TextLabel")
	t.Name = "Title"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.92, 0.44)
	t.Position = UDim2.fromScale(0.04, 0.05)
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = GOLD
	t.Text = "THE BELL"
	t.TextScaled = true
	t.Parent = g
	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.BackgroundTransparency = 1
	sub.Size = UDim2.fromScale(0.92, 0.42)
	sub.Position = UDim2.fromScale(0.04, 0.52)
	sub.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
	sub.TextColor3 = WHITE
	sub.Text = tostring(B.PLAQUE or "RING IT. NOTHING HAPPENS.")
	sub.TextScaled = true
	sub.TextWrapped = true
	sub.Parent = g
	-- post and crossbar
	bpart(m, "BEL_Post", Vector3.new(0.32, 5.2, 0.32), D * CFrame.new(0.95, 1.2 + 2.6, 0), BRASS, Enum.Material.Metal)
	bpart(m, "BEL_Arm", Vector3.new(1.4, 0.24, 0.22), D * CFrame.new(0.3, 6.25, 0), BRASS, Enum.Material.Metal)
	bpart(m, "BEL_Finial", Vector3.new(0.42, 0.42, 0.42), D * CFrame.new(0.95, 6.55, 0), BRASS, Enum.Material.Metal,
		false, Enum.PartType.Ball)
	-- the bell, hung under the arm's end; BEL_Hinge is where it rocks from
	local swing = Instance.new("Model")
	swing.Name = "BEL_Swing"
	swing.Parent = m
	local hingeCF = D * CFrame.new(-0.3, 6.1, 0)
	local hinge = bpart(swing, "BEL_Hinge", Vector3.new(0.3, 0.3, 0.3), hingeCF, BRASS_DARK, Enum.Material.Metal)
	-- a Cylinder part's axis is its X: turn it upright
	local up = CFrame.Angles(0, 0, math.rad(90))
	bpart(swing, "BEL_Crown", Vector3.new(0.35, 0.7, 0.7), hingeCF * CFrame.new(0, -0.3, 0) * up, BRASS, Enum.Material.Metal,
		false, Enum.PartType.Cylinder)
	bpart(swing, "BEL_Body", Vector3.new(1.05, 1.15, 1.15), hingeCF * CFrame.new(0, -0.95, 0) * up, BRASS, Enum.Material.Metal,
		false, Enum.PartType.Cylinder)
	bpart(swing, "BEL_Lip", Vector3.new(0.22, 1.5, 1.5), hingeCF * CFrame.new(0, -1.5, 0) * up, BRASS, Enum.Material.Metal,
		false, Enum.PartType.Cylinder)
	bpart(swing, "BEL_Clapper", Vector3.new(0.34, 0.34, 0.34), hingeCF * CFrame.new(0, -1.62, 0), BRASS_DARK,
		Enum.Material.Metal, false, Enum.PartType.Ball)
	swing.PrimaryPart = hinge
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.CastShadow = p.Name == "BEL_Plinth" or p.Name == "BEL_Body" end
	end
	-- the client's Robux prompt goes on this part (client/MoneyMoments)
	m:SetAttribute("BSBellPrompt", "BEL_Plinth")
	MoneyMoments.tidyStand(m)
	m.Parent = parent
	return m, ("BEL_BellStand at (%.1f, %.1f, %.1f) — %s"):format(D.Position.X, D.Position.Y, D.Position.Z, why)
end

--[[
	2026-10-11: what every stand gets, built here or found in the place:
	the plinth, trim, post, arm and finial are solid (you cannot walk
	through the stand), the swinging bell is not (a ring never shoves a
	player), an arm as deep as the post is thinned so their faces stop
	fighting, and the plaque says what the bell is for. Idempotent.
]]
local SOLID = { BEL_Plinth = true, BEL_PlinthTrim = true, BEL_Post = true, BEL_Arm = true, BEL_Finial = true }
function MoneyMoments.tidyStand(m: Instance)
	local B = MM.BELL or {}
	local swing = m:FindFirstChild("BEL_Swing")
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			if swing and p:IsDescendantOf(swing) then
				p.CanCollide = false
			elseif SOLID[p.Name] then
				p.CanCollide = true
			end
		end
	end
	local arm, post = m:FindFirstChild("BEL_Arm"), m:FindFirstChild("BEL_Post")
	if arm and post and arm:IsA("BasePart") and post:IsA("BasePart") and arm.Size.Z > post.Size.Z - 0.08 then
		arm.Size = Vector3.new(arm.Size.X, arm.Size.Y, math.max(post.Size.Z - 0.1, 0.1))
	end
	local plaque = m:FindFirstChild("BEL_Plaque")
	local sub = plaque and plaque:FindFirstChild("Sub", true)
	if sub and sub:IsA("TextLabel") and typeof(B.PLAQUE) == "string" then
		sub.Text = B.PLAQUE
		sub.TextWrapped = true
	end
	-- BLENDER 17 (2026-10-16): the brass-and-navy stand and a real bell over
	-- the Parts. The bell copy lives under BEL_Hinge inside BEL_Swing, so the
	-- ring's swing:PivotTo rocks it about the pin. Mesh parts are inert, so
	-- SOLID and the BSBellPrompt on BEL_Plinth are unchanged.
	if PropMesh and not m:GetAttribute("BSMesh") then
		local plinth = m:FindFirstChild("BEL_Plinth")
		local hinge = swing and swing:FindFirstChild("BEL_Hinge")
		if plinth and hinge and plinth:IsA("BasePart") and hinge:IsA("BasePart") then
			local okS, stand = pcall(PropMesh.attach, "BLS_Stand", plinth, { ref = "BLS_Plinth", anchored = true })
			local okB, bell = false, nil
			if okS and stand then
				okB, bell = pcall(PropMesh.attach, "BLS_Bell", hinge, { ref = "BLS_BellPin", anchored = true })
			end
			if okB and bell then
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
			elseif okS and stand then
				stand:Destroy()
			end
		end
	end
end

function MoneyMoments:_ring(_item: any)
	local B = MM.BELL or {}
	local stand = self.stand
	local swing = stand and stand:FindFirstChild("BEL_Swing")
	local where = stand and stand:FindFirstChild("BEL_Plinth")
	self.soundFn("MONEY_BELL", { volume = num(B.VOLUME, 1), source = where })
	if not (swing and swing:IsA("Model") and swing.PrimaryPart) then return end
	local home = swing:GetPivot()
	local swings = math.clamp(num(B.SWINGS, 3), 1, 8)
	task.spawn(function()
		local t0 = os.clock()
		local period = 0.55
		local total = swings * period
		while os.clock() - t0 < total and swing.Parent do
			local tt = os.clock() - t0
			local amp = math.rad(26) * (1 - tt / total)
			swing:PivotTo(home * CFrame.Angles(math.sin(tt / period * 2 * math.pi) * amp, 0, 0))
			RunService.Heartbeat:Wait()
		end
		if swing.Parent then swing:PivotTo(home) end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- the product handlers
-- ─────────────────────────────────────────────────────────────────────
function MoneyMoments:canDeliver(kind: string): (boolean, string)
	if kind == "RAIN" then return true, "" end
	if kind == "BAND" then
		local sp = self.setPieces
		if sp and sp.chimpBand then return true, "" end
		return false, "no SetPieces in this server: the band cannot come"
	end
	if kind == "BELL" then
		if self.stand and self.stand.Parent then return true, "" end
		return false, "no bell stand in this server"
	end
	return false, "unknown moment"
end

-- Purchases calls this from ProcessReceipt (and devGrant). true = granted.
function MoneyMoments:onProduct(plr: any, sku: string): boolean
	local kind = KIND_OF_SKU[sku]
	if not kind then return false end
	local ok, why = self:canDeliver(kind)
	if not ok then
		warn(("[MoneyMoments] %s cannot be delivered here: %s — left for later"):format(sku, why))
		return false
	end
	local ahead = self:enqueue(kind, plr)
	self:markBought(plr)
	local pu = self.purchases
	if pu and pu._push then
		local msg = if ahead <= 0 then nil
			elseif ahead == 1 then tostring(MM.NEXT or "Paid. You are next.")
			else (tostring(MM.QUEUED or "Paid. %d ahead of you."):format(ahead))
		if msg then pcall(function() pu:_push(plr, { kind = "queued", sku = sku, ahead = ahead, text = msg }) end) end
	end
	-- a moment that can start now starts now, not a tick later
	self:step()
	return true
end

-- ─────────────────────────────────────────────────────────────────────
-- THE FIRST-PURCHASE CARD
-- ─────────────────────────────────────────────────────────────────────
function MoneyMoments:markBought(plr: any)
	local id = tonumber(plr and plr.UserId)
	if not id then return end
	self.bought[id] = true
	local s = self.save
	if s and s.setSetting then
		pcall(function() s:setSetting(plr, "offerSeen", 1) end)
	end
end

function MoneyMoments:_ownsAnyPass(plr: any): boolean
	local pu = self.purchases
	if not pu then return false end
	for _, r in ipairs(pu.rows or Config.ROBUX) do
		if r.kind == "pass" then
			local ok, owns = pcall(function() return pu:ownsPassCached(plr, r.sku) end)
			if ok and owns then return true end
		end
	end
	return false
end

function MoneyMoments:offerState(plr: any, phase: string): any
	local seen = 0
	local s = self.save
	if s and s.get then
		local p = s:get(plr)
		seen = num(p and p.settings and p.settings.offerSeen, 0)
	end
	if self.offered[tonumber(plr.UserId) or 0] then seen = 1 end
	local row = Config.robuxBySku(tostring(OFFER.SKU or "BUNDLE_SIGNING_BONUS"))
	local pu = self.purchases
	local onSale = row ~= nil and (if pu and pu.onSale then pu:onSale(row) else Config.robuxOnSale(row))
	return {
		seen = seen,
		phase = phase,
		wantPhase = tostring(OFFER.PHASE or "SHOP"),
		ownsAny = self.bought[tonumber(plr.UserId) or 0] == true or self:_ownsAnyPass(plr),
		onSale = onSale == true,
	}
end

-- Send the card to one player. `force` (the dev panel) skips the rules and
-- does not set the flag.
function MoneyMoments:sendOffer(plr: any, force: boolean?): boolean
	local row = Config.robuxBySku(tostring(OFFER.SKU or "BUNDLE_SIGNING_BONUS"))
	if not row then return false end
	local pu = self.purchases
	if not (pu and pu._push) then return false end
	if not force then
		self.offered[tonumber(plr.UserId) or 0] = true
		local s = self.save
		if s and s.setSetting then pcall(function() s:setSetting(plr, "offerSeen", 1) end) end
	end
	pu:_push(plr, {
		kind = "offer", sku = row.sku, name = row.name,
		kicker = tostring(OFFER.KICKER or ""), line = tostring(OFFER.LINE or ""),
		dev = force == true,
	})
	return true
end

function MoneyMoments:onPhase(phase: string)
	if phase ~= tostring(OFFER.PHASE or "SHOP") then return end
	task.delay(num(OFFER.DELAY, 3), function()
		for _, plr in ipairs(self.playersFn()) do
			if plr.Parent and MoneyRules.offerDue(self:offerState(plr, phase)) then
				self:sendOffer(plr, false)
			end
		end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- start
-- ─────────────────────────────────────────────────────────────────────
function MoneyMoments:start()
	if self.started then return end
	self.started = true
	local pu = self.purchases

	-- the stand first, so RING THE BELL can deliver from the first receipt.
	-- The floor only: the menu place has no lift to stand it by. A server
	-- that cannot teleport (Studio, launch=LOCAL) plays its runs here, so it
	-- gets one too.
	local function standUp()
		if self.stand then return end
		local okS, res, report = pcall(MoneyMoments.buildStand, nil)
		if okS and res then
			self.stand = res
			pcall(MoneyMoments.tidyStand, res)   -- 2026-10-11: one already in the place too
			print("[MoneyMoments] " .. tostring(report))
		else
			warn("[MoneyMoments] no bell stand: " .. tostring(if okS then report else res))
		end
	end
	-- PRELIVE (2026-10-22): PlaceRole.whenFloor (was isGame() or not
	-- canTeleport(), the same rule decided once at boot): a live MENU that
	-- falls back to a local run gets the stand when the run starts
	local okR = pcall(function()
		local PlaceRole = require(Shared:WaitForChild("PlaceRole"))
		PlaceRole.whenFloor(standUp)
	end)
	if not okR then standUp() end

	if pu then
		for sku in pairs(KIND_OF_SKU) do
			pu:setProductHandler(sku, function(plr, _receipt, _row)
				return self:onProduct(plr, sku)
			end)
		end
		-- any other product bought counts as "bought" for the first-purchase
		-- card: wrap the handlers Main set (the receipt flow is untouched)
		for sku, fn in pairs(pu.productHandlers or {}) do
			if not KIND_OF_SKU[sku] then
				pu.productHandlers[sku] = function(plr, receipt, row)
					local r = fn(plr, receipt, row)
					if r ~= false then self:markBought(plr) end
					return r
				end
			end
		end
		pu:addPassListener(function(plr)
			-- joining with a pass, or buying one: either way, no card
			self.bought[plr.UserId] = true
		end)
	end

	if self.round and self.round.addPhaseListener then
		self.round:addPhaseListener(function(phase)
			self:onPhase(phase)
		end)
	end

	Players.PlayerRemoving:Connect(function(plr)
		self.bought[plr.UserId] = nil
		self.offered[plr.UserId] = nil
	end)

	self:_publish()
	task.spawn(function()
		while true do
			local ok, err = pcall(function() self:step() end)
			if not ok then warn("[MoneyMoments] step: " .. tostring(err)) end
			task.wait(0.25)
		end
	end)
end

-- ─────────────────────────────────────────────────────────────────────
-- dev panel (Studio only): the DATA group; the PLAYTEST tab's 8 · MONEY
-- rows alias these ids
-- ─────────────────────────────────────────────────────────────────────
function MoneyMoments:registerDevActions(dp: any)
	if not dp or not dp._add then return end
	local function add(def)
		def.group = def.group or "DATA"
		def.mutates = false
		def.studioOnly = true
		def.service = "moneyMoments"
		dp:_add(def)
	end
	for _, k in ipairs({ { "rain", "PROD_RAIN", "MAKE IT RAIN (FREE)" }, { "band", "PROD_BAND", "THE BAND (FREE)" },
		{ "bell", "PROD_BELL", "RING THE BELL (FREE)" } }) do
		add({ id = "money." .. k[1], label = k[3], sub = "Purchases:devGrant — the real delivery, no receipt",
			run = function(ctx, plr, _a)
				local ok, msg = ctx.svc.purchases:devGrant(plr, k[2])
				local mm = ctx.svc.moneyMoments
				return ok, msg .. (" · %d waiting or running"):format(mm:waiting())
			end })
	end
	add({ id = "money.queueTwo", label = "TWO RAINS AT ONCE", sub = "the second one queues",
		run = function(ctx, plr, _a)
			ctx.svc.purchases:devGrant(plr, "PROD_RAIN")
			local ok, msg = ctx.svc.purchases:devGrant(plr, "PROD_RAIN")
			return ok, msg .. (" · queue now %d"):format(ctx.svc.moneyMoments:waiting())
		end })
	add({ id = "money.status", group = "INFO", label = "MONEY MOMENTS", sub = "the queue and the stand",
		run = function(ctx, _plr, _a) return true, ctx.svc.moneyMoments:describe() end })
	add({ id = "money.toBell", label = "STAND ME AT THE BELL", sub = "beside the bell stand by the lift",
		run = function(ctx, plr, _a)
			local mm = ctx.svc.moneyMoments
			local plinth = mm.stand and mm.stand:FindFirstChild("BEL_Plinth")
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if not plinth then return false, "No bell stand in this server." end
			if not root then return false, "No character." end
			local at = plinth.CFrame * CFrame.new(0, 2.6, -4)
			root.CFrame = CFrame.lookAt(at.Position, Vector3.new(plinth.Position.X, at.Position.Y, plinth.Position.Z))
			return true, "At the bell. The prompt shows once PROD_BELL is on sale (DEV: ring it with RING THE BELL)."
		end })
	add({ id = "money.deskMoves", label = "THE DESK MOVES (FREE)", sub = "Studio grant: the four new emotes in the pill",
		run = function(ctx, plr, _a)
			local ok, msg = ctx.svc.purchases:devGrantPass(plr, "PASS_DESK_MOVES", true)
			local m = ctx.svc.mechanics
			if m and m._sendEmotes then m:_sendEmotes(plr) end
			return ok, msg
		end })
	local Poses = require(Shared:WaitForChild("EmotePoses"))
	for _, id in ipairs(Poses.DESK_MOVES or {}) do
		add({ id = "money.emote." .. id, group = "STUNTS", label = Poses.EMOTES[id].label,
			sub = "THE DESK MOVES emote, on you (grants the pass for the session)",
			run = function(ctx, plr, _a)
				ctx.svc.purchases:devGrantPass(plr, "PASS_DESK_MOVES", true)
				local m = ctx.svc.mechanics
				if not m then return false, "Mechanics is not running." end
				m:_sendEmotes(plr)
				return m:emote(plr, id)
			end })
	end
	add({ id = "money.executive", label = "THE EXECUTIVE PACKAGE (FREE)", sub = "Studio grant: all five passes through the bundle",
		run = function(ctx, plr, _a)
			local ok, msg = ctx.svc.purchases:devGrantPass(plr, "BUNDLE_EXECUTIVE", true)
			local m = ctx.svc.mechanics
			if m and m._sendEmotes then m:_sendEmotes(plr) end
			return ok, msg
		end })
	add({ id = "money.goldFlex", label = "GOLD FLEX, NO CASH GUN", sub = "the pass alone puts a gold money gun in your backpack",
		run = function(ctx, plr, _a)
			local ok, msg = ctx.svc.purchases:devGrantPass(plr, "PASS_GOLD_FLEX", true)
			task.wait(0.3)
			local gun = nil
			local places = {}
			local bp = plr:FindFirstChildOfClass("Backpack")
			if bp then table.insert(places, bp) end
			if plr.Character then table.insert(places, plr.Character) end
			for _, where in ipairs(places) do
				for _, c in ipairs(where:GetChildren()) do
					if c:IsA("Tool") and c:GetAttribute("BSCosmetic") == "MONEY_GUN" then gun = c end
				end
			end
			if not gun then return false, msg .. " · NO money gun in the backpack" end
			return ok, msg .. (" · the gun is there, gold = %s"):format(tostring(gun:GetAttribute("BSGoldFlex") == true))
		end })
	add({ id = "money.offer", label = "THE FIRST-PURCHASE CARD", sub = "sends you the card (does not set the flag)",
		run = function(ctx, plr, _a)
			local ok = ctx.svc.moneyMoments:sendOffer(plr, true)
			return ok, if ok then "Sent. One card, no timer; CLOSE it." else "Could not send."
		end })
	add({ id = "money.offerReset", label = "FORGET I SAW THE CARD", sub = "settings.offerSeen = 0 (the real flag)",
		run = function(ctx, plr, _a)
			local mm = ctx.svc.moneyMoments
			mm.offered[plr.UserId] = nil
			mm.bought[plr.UserId] = nil
			local s = ctx.svc.save
			if s then return s:setSetting(plr, "offerSeen", 0) end
			return false, "no Save"
		end })
	add({ id = "money.passesOff", label = "TAKE THE M1 PASSES BACK", sub = "ends the Studio grants above",
		run = function(ctx, plr, _a)
			for _, s in ipairs({ "PASS_DESK_MOVES", "BUNDLE_EXECUTIVE", "PASS_GOLD_FLEX" }) do
				ctx.svc.purchases:devGrantPass(plr, s, false)
			end
			local m = ctx.svc.mechanics
			if m and m._sendEmotes then m:_sendEmotes(plr) end
			return true, "Taken back. Nothing was saved."
		end })
end

function MoneyMoments:describe(): string
	local q = {}
	for _, it in ipairs(self.queue) do table.insert(q, it.kind .. ":" .. it.name) end
	local last = self.played[#self.played]
	return ("MoneyMoments: now %s · queue [%s] · next allowed in %.0f s · stand %s · last %s"):format(
		if self.current then self.current.kind else "nothing",
		table.concat(q, ", "),
		math.max(self.readyAt - self.clock(), 0),
		if self.stand and self.stand.Parent then "built" else "MISSING",
		if last then (last.kind .. " by " .. last.name) else "none")
end

return MoneyMoments
