--!nonstrict
--[[
	Golf — THE BACK NINE, the server half (MINI GOLF, 2026-10-16;
	docs/MINIGOLF_DESIGN_2026-10-16.md, docs/MINIGOLF_CODE_2026-10-16.md).
	Five holes, par 12, on the west strip of the main floor. The server
	decides every roll (shared/GolfCourse.simulate) and every client plays it
	back from the 30 Hz samples, so all screens agree, moving obstacles and all.

	Interactables owns this (`it.golf`, constructed guarded like Putt) and
	routes kinds GOLF / GOLF_BALL here with the WHOLE request:

	  take      at THE PRO SHOP rack (TAKE A PUTTER): the putter
	            (Inventory, unique, equipped), a round (hole 1, 0 strokes) and
	            your ball on a free spot of tee 1. Refused: HOTBAR FULL (the
	            Inventory toast), COURSE FULL at MAX_GOLFERS, COLLAPSE, a body
	            held by a beat. Already on the course: the putter comes back.
	  address   (the PUTT prompt on your own ball, or a click): within
	            ADDRESS_DIST of YOUR ball, the putter in your hand (equipped
	            for you if it is in the hotbar or the bag). FX.GOLF_READY.
	  charge / cancel / leave   the hoop's two-remote hold
	  stroke    { held, aim, at }: the hold checked the hoop's way
	            (GolfCourse.hold, HOLD_SLACK), p = GolfCourse.power(held)
	            (x SHRED_POWER from the pit), contact T0 = clamp(at, now -
	            LAG_MAX, now) + DOWNSWING, the server's noise (aim sigma,
	            power jitter, a logged seed), the sim, FX.GOLF_STROKE to
	            everyone. One ball in flight per golfer; a stroke during a
	            roll, from too far, or at someone else's ball is refused.
	  quit      the round is abandoned (nothing is posted)

	Scoring: holed -> FX.GOLF_HOLED (the word, the round so far), the next
	tee NEXT_TEE_DELAY later; at par + CAP_OVER_PAR without holing the ball is
	picked up (TAKE THE MULLIGAN, scored par + 3); after hole 5 the round card
	(FX.GOLF_ROUND), the ball into the ball return, the putter out of the
	hotbar PUTTER_BACK_DELAY later, the board's BEST ROUND TODAY.

	Leaving early: QUIT, LEAVE_DIST from the course box for LEAVE_GRACE,
	IDLE_ABANDON with no stroke, COLLAPSE -> "ROUND ABANDONED. NOBODY SAW."
	Death keeps the round (the putter comes back); leaving the server takes
	everything of yours. PREP resets today's board.

	Luck (no cash, no Bank: golf pays nothing): a hole in one 15 s, a round
	under par 10 s, through the hoop's own Fortune.addLuck handler, only
	while TRADING, behind GOLF.LUCK.ENABLED, halved for every lucky grant in
	WINDOW, nothing under MIN_GRANT.

	Replicated state (the clients draw everything from these):
	  player     BSGolfOn, BSGolfHole, BSGolfStroke, BSGolfCard "1,3,-,-,-",
	             BSGolfOrder (the ball's tint), BSGolfLabel (DisplayName)
	  character  BSGolfPose, BSGolfPoseAt (server time), BSGolfChargeAt,
	             BSGolfP (GolfPoses.client animates every golfer from these)
	  GLF_Board  BSGolfBest / BestBy / BestLabel / BestRel, BSGolfAces /
	             AceLast, BSGolfOn / OnHoles, BSGolfLast / LastLabel / LastRel
	  the ball   BSKind GOLF_BALL, BSGolfOwner (Player.Name; the prompt is
	             ownerOnly), BSGolfOrder

	GOLF v2 (2026-10-21; docs/MINIGOLF_V2_2026-10-21.md):
	  * ONLY BETWEEN TRADING DAYS. The course is built when the phase opens it
	    (GolfCourse.openIn: LOBBY, DEBRIEF, SHOP, PREP) and destroyed when it
	    closes (TRADING, SETTLEMENT, COLLAPSE, CASHOUT). A round PARKS: a roll
	    in flight is settled at once, the ball is saved where it lies (rec.pos),
	    the putter is taken back and THE FIRM says so on the phone. The next
	    window rebuilds the course and puts every parked ball back; the card
	    carries over. Idle and leave timers only count while it is open.
	  * SPREAD OUT. Each hole has its own frame (GolfCourse.at / yawToLocal):
	    the client aims in world yaw, the sim runs in the hole's, as tuned.
	    The leave check measures from your current hole.
	  * LUCK AT THE BELL. Golf no longer runs while TRADING, so luck earned in
	    an intermission is banked and paid when the next trading day opens.
	  * LOOKS (Cash cosmetics + PASS_COURSE): the putter's finish, the ball's
	    pattern, the roll's trail, the gold flag and the meter's LAST tick.
	    Cosmetic or convenience only: the sim never asks who owns what.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Defs = require(Shared:WaitForChild("InteractDefs"))
local GolfCourse = require(Shared:WaitForChild("GolfCourse"))
local Build = require(script.Parent:WaitForChild("GolfCourseBuild"))

local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

-- GOLF v2 (2026-10-21): the intermission window lives in one registry (a later sport shares it)
local Activities: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("IntermissionActivities", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()

-- PRELIVE (2026-10-22): a live MENU that teleports hosts no floor: nobody
-- there can reach the course (they are frozen in the menu), so it is never
-- built there; a local fallback run (PlaceRole BS_FloorLive) brings it back
local PlaceRole: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PlaceRole", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
local function floorHere(): boolean
	if not PlaceRole then return true end
	local ok, yes = pcall(PlaceRole.hostsFloor)
	return not ok or yes == true
end

local ID = Defs.ID
local FX = Defs.FX
local K = GolfCourse.K
local PUTTER = "GOLF_PUTTER"
local PUTTER_LABEL = "THE EXECUTIVE PUTTER"

local function G(): any
	return (Config.INTERACT :: any).GOLF or GolfCourse.DEFAULT
end

-- GOLF v2 (2026-10-21): is the course out in this phase (the registry's word, else GolfCourse's)
local function openIn(phase: string?): boolean
	if Activities and Activities.get and Activities.get("GOLF") then
		return Activities.isOpen("GOLF", phase)
	end
	return GolfCourse.openIn(phase)
end
local function R(key: string, default: number): number
	local r = G().ROUND or {}
	return tonumber(r[key]) or default
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function studioLog(fmt: string, ...)
	if RunService:IsStudio() then print("[Golf] " .. fmt:format(...)) end
end

local Golf = {}
Golf.__index = Golf

function Golf.new(interact: any)
	local self = setmetatable({}, Golf)
	self.it = interact
	self.rounds = {} :: { [string]: any } -- Player.Name -> the round
	self.rng = Random.new()
	self.luckLog = {} :: { [string]: { number } }
	self.token = 0
	self.conns = {} :: { RBXScriptConnection }
	self.today = { best = 0, bestBy = "", bestLabel = "", bestRel = 0, aces = 0, aceLast = "", last = 0, lastLabel = "", lastRel = 0 }
	self.course = nil :: Model?
	self.board = nil :: Model?
	self.rack = nil :: Model?
	self.open = false -- GOLF v2 (2026-10-21): out only between trading days
	self.bankedLuck = {} :: { [string]: number } -- GOLF v2: luck earned off the clock, paid at the bell
	self.looks = nil :: any -- GOLF v2: { equipped = fn(plr), ownsPass = fn(plr, sku) } (Main)
	if G().ENABLED == false then return self end
	if Activities then
		Activities.register({ id = "GOLF", name = "THE BACK NINE", phases = G().OPEN_PHASES or GolfCourse.DEFAULT.OPEN_PHASES })
	end

	-- the balls' folder
	local f = Workspace:FindFirstChild("BS_Golf")
	if not f then
		f = Instance.new("Folder")
		f.Name = "BS_Golf"
		f.Parent = Workspace
	end
	local balls = f:FindFirstChild("Balls")
	if not balls then
		balls = Instance.new("Folder")
		balls.Name = "Balls"
		balls.Parent = f
	end
	self.balls = balls

	-- THE EXECUTIVE PUTTER: a template. NOT in interact.toolTemplates (that
	-- table is the cosmetic kit the spawn hands out to owners); ItemArt
	-- photographs it from `it.golf.putter`, the hotbar draws its own parts.
	local okP, tool = pcall(function() return self:_buildPutter() end)
	if okP and tool then
		self.putter = tool
	else
		warn("[Golf] the putter failed to build: " .. tostring(tool))
	end

	-- GOLF v2 (2026-10-21): the course, from code (the CornerDesk pattern), but
	-- only if this phase opens it (a fresh server and the menu place: LOBBY)
	local phase = interact and interact.phase
	if not phase and interact and interact.round then
		local okP, p = pcall(function() return interact.round.phase end)
		if okP then phase = p end
	end
	self:_setOpen(openIn(phase), "boot")
	-- PRELIVE (2026-10-22): a live MENU's local run: the course comes out
	-- when the floor goes live, if this phase opens it
	if PlaceRole and not floorHere() then
		pcall(PlaceRole.whenFloor, function()
			local cur = interact and interact.phase
			if not cur and interact and interact.round then
				local okC, c = pcall(function() return interact.round.phase end)
				if okC then cur = c end
			end
			if G().ENABLED ~= false then self:_setOpen(openIn(cur), "floor live") end
		end)
	end
	self:_syncBoard()
	-- the watcher: leaving the course, idling, a player gone (1 Hz)
	local acc = 0
	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 then return end
		acc = 0
		local okW, err = pcall(function() self:_watch() end)
		if not okW then warn("[Golf] watch: " .. tostring(err)) end
	end))
	-- a respawn keeps the round: the putter comes back
	local function hook(plr: Player)
		table.insert(self.conns, plr.CharacterAdded:Connect(function()
			task.delay(1, function()
				local rec = self.rounds[plr.Name]
				if not rec or rec.plr ~= plr then return end
				rec.addressed, rec.chargeAt = false, nil
				if not self.it:_carries(plr, PUTTER) then self:_givePutter(plr, false) end
			end)
		end))
	end
	for _, plr in ipairs(Players:GetPlayers()) do hook(plr) end
	table.insert(self.conns, Players.PlayerAdded:Connect(hook))
	return self
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE PUTTER (mesh first: GLF_Putter; else Parts). The tool's frame: the
-- Handle is the grip, the shaft runs down its -Y, the face looks along -X
-- (the target, to the golfer's left at ADDRESS). Tool.Grip hangs the shaft
-- at LIE_DEG from RightGripAttachment (whose Y is the hand's forward).
-- ═══════════════════════════════════════════════════════════════════════
function Golf:_buildPutter(): Tool
	local P = G().PUTTER or {}
	local lie = tonumber(P.LIE_DEG) or 70
	local shaftLen = tonumber(P.SHAFT) or 2.9
	local tool = Instance.new("Tool")
	tool.Name = PUTTER
	tool.ToolTip = PUTTER_LABEL
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("BSLabel", PUTTER_LABEL)
	tool:SetAttribute("BSGolfPutter", true)

	local function bit(name: string, size: Vector3, cf: CFrame, colour: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = colour
		p.Material = mat or Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		return p
	end

	local handle = bit("Handle", Vector3.new(0.16, 0.7, 0.16), CFrame.new(), Color3.fromRGB(22, 24, 30), Enum.Material.Rubber)
	handle.Parent = tool
	local function weld(p: BasePart)
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		local w = Instance.new("Weld")
		w.Name = "BS_PutterWeld"
		w.Part0 = handle
		w.Part1 = p
		w.C0 = handle.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
	end
	-- the toe's direction in the handle's frame at this lie (the head's -Z)
	local tilt = CFrame.Angles(math.rad(-(90 - lie)), 0, 0)
	local shaftEnd = Vector3.new(0, -0.35 - shaftLen, 0)
	local toe = tilt:VectorToWorldSpace(Vector3.new(0, 0, -1))
	local headCentre = shaftEnd + toe * 0.22

	local tpl = PropMesh and PropMesh.template and PropMesh.template("GLF_Putter")
	if tpl then
		-- the mesh, its pivot (the grip point) on the Handle's grip
		local m = PropMesh.clone("GLF_Putter")
		if m then
			-- MINI GOLF (2026-10-17): measured on her avatar in Studio. The Handle's frame IS
			-- the mesh's authoring frame (origin PTR_Hand, the shaft down toward -X at the
			-- 70 deg lie, the head along X, toe -X). The two markers ship as 0.02 cubes:
			-- read, then destroyed. The face that meets the ball is the head's +Z side,
			-- the insert's side (2026-10-17: batch 19 re-exported it as a right-hander's blade).
			m:PivotTo(CFrame.new())
			handle.Transparency = 1
			local mark = PropMesh.part(m, "PTR_HeadCentre")
			-- (2026-10-17): the striking face is +Z: the batch 19 mesh is right-handed (its marker is
			-- at +0.110); abs() also keeps a batch 18 PropLibrary (marker -0.110) right
			headCentre = if mark then Vector3.new(mark.Position.X, mark.Position.Y, math.abs(mark.Position.Z))
				else Vector3.new(-1.24, -2.776, 0.11)
			for _, nm in ipairs({ "PTR_HeadCentre", "PTR_Hand" }) do
				local p = PropMesh.part(m, nm)
				if p then p:Destroy() end
			end
			for _, p in ipairs(PropMesh.parts(m)) do weld(p) end
			for _, a in ipairs(m:GetDescendants()) do
				if a:IsA("Attachment") then a:Destroy() end
			end
			m.Parent = tool
			tool:SetAttribute("BSGolfPutterFrom", "GLF_Putter")
		end
	end
	if not tool:GetAttribute("BSGolfPutterFrom") then
		-- the Parts putter: a black grip with a navy band, a chrome shaft, a brass blade
		local band = bit("PTR_Band", Vector3.new(0.17, 0.08, 0.17), CFrame.new(0, -0.22, 0), Color3.fromRGB(27, 39, 80))
		band.Parent = tool
		weld(band)
		local shaft = bit("PTR_Shaft", Vector3.new(0.07, shaftLen, 0.07), CFrame.new(0, -0.35 - shaftLen / 2, 0),
			Color3.fromRGB(205, 210, 220), Enum.Material.Metal)
		shaft.Reflectance = 0.25
		shaft.Parent = tool
		weld(shaft)
		local headCf = CFrame.new(headCentre) * tilt
		local head = bit("PTR_Head", Vector3.new(0.26, 0.22, 0.7), headCf, Color3.fromRGB(170, 118, 46), Enum.Material.Metal)
		head.Parent = tool
		weld(head)
		local sight = bit("PTR_Sight", Vector3.new(0.02, 0.225, 0.3), headCf * CFrame.new(0, 0.002, 0), Color3.fromRGB(240, 242, 246))
		sight.Parent = tool
		weld(sight)
		tool:SetAttribute("BSGolfPutterFrom", "Parts")
	end
	-- the two points the client measures (§4.4)
	local mesh = tool:GetAttribute("BSGolfPutterFrom") == "GLF_Putter"
	local a = Instance.new("Attachment")
	a.Name = "PTR_HeadCentre"
	a.Position = if mesh then headCentre else headCentre + Vector3.new(-0.13, 0, 0) -- the face
	a.Parent = handle
	local h = Instance.new("Attachment")
	h.Name = "PTR_Hand"
	h.Position = if mesh then Vector3.zero else Vector3.new(0, 0.2, 0)
	h.Parent = handle
	tool.Grip = CFrame.new(0, 0.2, 0) * CFrame.Angles(math.rad(-(180 - lie)), 0, 0)
	if mesh then
		-- MINI GOLF (2026-10-17): solved on her avatar at ADDRESS (GolfPoses.ADDRESS'
		-- right arm, the wrist turned onto the shaft): the right hand 0.31 down the grip,
		-- the shaft through the fist, the head toe-out at the 70 deg lie with its sole
		-- flat, its +Z face to the target. GolfPoses.client raises or lowers both arms
		-- (a measured pitch per body) until the head sits on the felt.
		tool.Grip = CFrame.new(-0.1079, -0.2905, 0, -0.4260, -0.0764, 0.9015, 0.2961, 0.9298, 0.2187, -0.8549, 0.3601, -0.3735):Orthonormalize()
	end

	local store = ServerStorage:FindFirstChild("BrokeStreet_Tools")
	if not store then
		store = Instance.new("Folder")
		store.Name = "BrokeStreet_Tools"
		store.Parent = ServerStorage
	end
	local old = store:FindFirstChild(PUTTER)
	if old then old:Destroy() end
	tool.Parent = store
	return tool
end

function Golf:_givePutter(plr: Player, equip: boolean): boolean
	if not self.putter then return false end
	local tool = self.putter:Clone()
	-- GOLF v2 (2026-10-21): the putter's finish (a Cash skin, or the pass's)
	local okL, err = pcall(function() self:_skinPutter(tool, plr) end)
	if not okL then warn("[Golf] putter skin: " .. tostring(err)) end
	local ok = self.it:_giveTool(plr, tool, { unique = true, equip = equip, label = PUTTER_LABEL })
	return ok == true
end

--[[
	GOLF v2 (2026-10-21): LOOKS. Cash cosmetics (Config.COSMETICS, kinds
	putter / golfball / golftrail, equipped through Save like any other) and
	THE CORNER OFFICE COURSE PASS (Config.INTERACT.GOLF.PASS_SKU). Main wires
	`setLooks { equipped = save:equippedOf, ownsPass = purchases:ownsPassCached }`.
	Nothing here touches the sim, the hold, the aim error or the luck: a skin
	is paint, and the pass's meter tick only shows where your LAST stroke was
	(the % the flash already told you). The board stays fair.
]]
function Golf:setLooks(fns: any)
	self.looks = fns
end

local function passSku(): string
	return tostring(G().PASS_SKU or "PASS_COURSE")
end

function Golf:_pro(plr: Player): boolean
	local L = self.looks
	if not (L and L.ownsPass) then return false end
	local ok, owns = pcall(L.ownsPass, plr, passSku())
	return ok and owns == true
end

-- (putterId, ballId, trailId, pro) for this player; nil = the house look
function Golf:_looksOf(plr: Player): (string?, string?, string?, boolean)
	local L = self.looks
	local eq: any = {}
	if L and L.equipped then
		local ok, e = pcall(L.equipped, plr)
		if ok and typeof(e) == "table" then eq = e end
	end
	local skins = G().SKINS or {}
	local pro = self:_pro(plr)
	local function pick(kind: string, passDefault: string?): string?
		local id = eq[kind]
		if typeof(id) == "string" and skins[id] then return id end
		if pro and passDefault and skins[passDefault] then return passDefault end
		return nil
	end
	local P = G().PASS or {}
	return pick("putter", P.PUTTER), pick("golfball", nil), pick("golftrail", P.TRAIL), pro
end

local function rgb(t: any, fallback: Color3): Color3
	if typeof(t) == "Color3" then return t end
	if typeof(t) == "table" and #t >= 3 then return Color3.fromRGB(t[1], t[2], t[3]) end
	return fallback
end

-- the putter's finish: part by part, by name (mesh: PTR_*; Parts: PTR_Head / Shaft / Band / Sight)
function Golf:_skinPutter(tool: Tool, plr: Player)
	local id = self:_looksOf(plr)
	if not id then return end
	local S = (G().SKINS or {})[id]
	if not S then return end
	tool:SetAttribute("BSGolfSkin", id)
	for _, p in ipairs(tool:GetDescendants()) do
		if not p:IsA("BasePart") or p.Name == "Handle" then continue end
		local n = p.Name
		local c: Color3? = nil
		if n:find("Line") or n:find("Sight") then
			c = rgb(S.line, p.Color)
		elseif n:find("Insert") then
			c = rgb(S.insert, p.Color)
		elseif n:find("Head") then
			c = rgb(S.head, p.Color)
		elseif n:find("Shaft") then
			c = rgb(S.shaft, p.Color)
		elseif n:find("Grip") or n:find("Band") then
			c = rgb(S.grip, p.Color)
		end
		if c then
			p.Color = c
			if p:IsA("MeshPart") then pcall(function() (p :: MeshPart).TextureID = "" end) end
			if S.metal and (n:find("Head") or n:find("Shaft")) then
				p.Material = Enum.Material.Metal
				p.Reflectance = tonumber(S.reflect) or 0.15
			end
		end
	end
end

-- the ball's pattern (a body colour and thin rings, welded) and its trail (an attribute the clients read)
function Golf:_skinBall(rec: any, ball: BasePart, skin: Model?)
	local plr = rec.plr
	if not plr then return end
	local putterId, ballId, trailId, pro = self:_looksOf(plr)
	rec.lookKey = ("%s|%s|%s|%s"):format(tostring(putterId), tostring(ballId), tostring(trailId), tostring(pro))
	ball:SetAttribute("BSGolfTrail", trailId)
	ball:SetAttribute("BSGolfGoldFlag", if pro then true else nil)
	if not ballId then return end
	local S = (G().SKINS or {})[ballId]
	if not S then return end
	ball:SetAttribute("BSGolfSkin", ballId)
	local body = rgb(S.body, ball.Color)
	ball.Color = body
	if skin then
		for _, p in ipairs(skin:GetDescendants()) do
			if p:IsA("BasePart") and p.Name == "GLF_BallBody" then p.Color = body end
			if p:IsA("BasePart") and p.Name == "GLF_BallLine" and S.line then p.Color = rgb(S.line, p.Color) end
		end
	else
		local line = ball:FindFirstChild("GLF_BallLine")
		if line and line:IsA("BasePart") and S.line then line.Color = rgb(S.line, line.Color) end
	end
	local r = K(nil, "BALL_R")
	for k, ring in ipairs(S.rings or {}) do
		-- a ring: a thin disc across the ball at `off` (fraction of r along the ring's axis),
		-- the axis turned `yaw` / `roll` degrees from the ball's X
		local off = math.clamp(tonumber(ring.off) or 0, -0.9, 0.9) * r
		local d = 2 * math.sqrt(math.max(r * r - off * off, 0)) + 0.012
		local cf = ball.CFrame * CFrame.Angles(0, math.rad(tonumber(ring.yaw) or 0), math.rad(tonumber(ring.roll) or 0))
			* CFrame.new(off, 0, 0)
		local p = Instance.new("Part")
		p.Name = "GLF_BallRing" .. k
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(tonumber(ring.w) or 0.03, d, d)
		p.CFrame = cf
		p.Color = rgb(ring.c, Color3.new(1, 1, 1))
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = ball, p
		w.C0 = ball.CFrame:ToObjectSpace(cf)
		w.Parent = p
		p.Parent = ball
		table.insert(rec.vis, { p, 0 })
	end
end

-- a profile changed (an equip, a purchase): a round's ball and putter take the new look
function Golf:refreshLooks(plr: Player)
	local rec = self.rounds[plr.Name]
	if not rec or rec.plr ~= plr then return end
	local a, b, c, pro = self:_looksOf(plr)
	local key = ("%s|%s|%s|%s"):format(tostring(a), tostring(b), tostring(c), tostring(pro))
	if rec.lookKey == nil then rec.lookKey = key end
	if rec.lookKey == key then return end
	rec.lookKey = key
	self:_syncPlayer(rec)
	if rec.ball and rec.ball.Parent and not rec.rolling then
		local shown = not rec.between
		rec.ball:Destroy()
		rec.ball = nil
		self:_ensureBall(rec)
		self:_showBall(rec, shown)
	end
	-- the putter: swapped if it is carried (the hotbar keeps the same slot by key)
	if self.it:_carries(plr, PUTTER) and not rec.addressed then
		self:_takePutterBack(plr)
		self:_givePutter(plr, false)
	end
end

function Golf:_takePutterBack(plr: Player)
	local inv = self.it.inventory
	if inv then
		pcall(inv.remove, plr, PUTTER)
	end
	for _, where in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
		if where then
			local t = where:FindFirstChild(PUTTER)
			if t and t:IsA("Tool") then t:Destroy() end
		end
	end
end

-- the putter in the hand: equipped from the hotbar or out of the bag, else a new one
function Golf:_handPutter(plr: Player): boolean
	if self.it:_holding(plr, PUTTER) then return true end
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	local bp = plr:FindFirstChildOfClass("Backpack")
	local t = bp and bp:FindFirstChild(PUTTER)
	if t and t:IsA("Tool") and hum then
		pcall(function() hum:EquipTool(t) end)
		return true
	end
	local inv = self.it.inventory
	if inv then
		local okH, where = pcall(inv.has, plr, PUTTER)
		if okH and where == "bag" then
			local okU = pcall(inv.unstash, plr, PUTTER, true)
			if okU then return true end
		end
	end
	return self:_givePutter(plr, true)
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE BALLS
-- ═══════════════════════════════════════════════════════════════════════
local function tint(order: number): Color3
	local t = GolfCourse.BALL_TINTS[((order - 1) % #GolfCourse.BALL_TINTS) + 1]
	return Color3.fromRGB(t[1], t[2], t[3])
end

function Golf:_makeBall(rec: any): BasePart
	local r = K(nil, "BALL_R")
	local ball = Instance.new("Part")
	ball.Name = "Ball_" .. rec.name
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * (r * 2)
	ball.Color = tint(rec.order)
	ball.Material = Enum.Material.SmoothPlastic
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = true
	local vis: { any } = {}
	local skin = PropMesh and PropMesh.attach and PropMesh.attach("GLF_Ball", ball, { fit = Vector3.one * (r * 2), hide = true })
	if skin then
		for _, p in ipairs(PropMesh.parts(skin)) do
			if p.Name == "GLF_BallBody" then p.Color = ball.Color end
			table.insert(vis, { p, p.Transparency })
		end
	else
		table.insert(vis, { ball, 0 })
		-- the thin navy alignment line (a great circle), so the roll reads
		local line = Instance.new("Part")
		line.Name = "GLF_BallLine"
		line.Shape = Enum.PartType.Cylinder
		line.Size = Vector3.new(0.03, r * 2 + 0.01, r * 2 + 0.01)
		line.Color = if rec.order == 2 then Color3.fromRGB(240, 242, 246) else Color3.fromRGB(27, 39, 80)
		line.CanCollide, line.CanQuery, line.CanTouch, line.Massless = false, false, false, true
		line.CFrame = ball.CFrame
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = ball, line
		w.Parent = line
		line.Parent = ball
		table.insert(vis, { line, 0 })
	end
	rec.vis = vis
	-- GOLF v2 (2026-10-21): the ball's pattern and trail (Cash skins; PASS_COURSE)
	local okS, errS = pcall(function() self:_skinBall(rec, ball, skin) end)
	if not okS then warn("[Golf] ball skin: " .. tostring(errS)) end
	ball:SetAttribute(Defs.ATTR_KIND, ID.GOLF_BALL)
	ball:SetAttribute(Defs.ATTR_SLOT, 2)
	ball:SetAttribute(Defs.ATTR_PROMPT_PART, ball.Name)
	ball:SetAttribute("BSGolfRole", "ball")
	ball:SetAttribute("BSGolfOwner", rec.name)
	ball:SetAttribute("BSGolfLabel", rec.label)
	ball:SetAttribute("BSGolfOrder", rec.order)
	ball.Parent = self.balls
	CollectionService:AddTag(ball, Defs.TAG)
	return ball
end

function Golf:_showBall(rec: any, shown: boolean)
	for _, v in ipairs(rec.vis or {}) do
		local p = v[1]
		if p and p.Parent then p.Transparency = if shown then v[2] else 1 end
	end
end

-- the ball at (u, v) on hole `rec.hole`, at its lie's height
-- GOLF v2 (2026-10-21): in that hole's own frame; the height is kept for a
-- parked ball (the pit's lie)
function Golf:_putBall(rec: any, u: number, v: number, h: number?)
	rec.pos = { u, v }
	rec.h = h or 0
	if rec.ball and rec.ball.Parent then
		rec.ball.CFrame = CFrame.new(GolfCourse.at(rec.hole, u, v, h or 0))
	end
end

-- GOLF v2 (2026-10-21): a ball for a round that has none (unparked, or a new tee)
function Golf:_ensureBall(rec: any)
	if rec.parked or (rec.ball and rec.ball.Parent) then return end
	rec.ball = self:_makeBall(rec)
	if rec.pos then self:_putBall(rec, rec.pos[1], rec.pos[2], rec.h) end
end

-- a free spot on hole i's tee (the one with the fewest balls on it)
function Golf:_teeSpot(i: number, except: any): { number }
	local best, bestN = nil, math.huge
	for _, s in ipairs(GolfCourse.teeSpots(i)) do
		local n = 0
		for _, other in pairs(self.rounds) do
			if other ~= except and other.hole == i and other.pos then
				if math.abs(other.pos[1] - s[1]) + math.abs(other.pos[2] - s[2]) < 0.35 then n += 1 end
			end
		end
		if n < bestN then best, bestN = s, n end
	end
	return best or GolfCourse.HOLES[i].tee
end

-- ═══════════════════════════════════════════════════════════════════════
-- STATE THE CLIENTS DRAW
-- ═══════════════════════════════════════════════════════════════════════
function Golf:_setPose(rec: any, pose: string?, extra: any?)
	local char = rec.plr and rec.plr.Character
	if not char then return end
	if rec.parked then pose, extra = nil, nil end -- GOLF v2: no golf pose while trading
	char:SetAttribute("BSGolfPose", pose)
	char:SetAttribute("BSGolfPoseAt", serverNow())
	if extra then
		for k, v in pairs(extra) do char:SetAttribute(k, v) end
	end
end

function Golf:_syncPlayer(rec: any)
	local plr = rec.plr
	if not plr or plr.Parent == nil then return end
	-- GOLF v2 (2026-10-21): a parked round keeps its card but hides it (BSGolfParked)
	plr:SetAttribute("BSGolfOn", if rec.parked then nil else true)
	plr:SetAttribute("BSGolfParked", if rec.parked then true else nil)
	plr:SetAttribute("BSGolfPro", if self:_pro(plr) then true else nil)
	plr:SetAttribute("BSGolfHole", rec.hole)
	plr:SetAttribute("BSGolfStroke", rec.strokes)
	plr:SetAttribute("BSGolfCard", GolfCourse.cardString(rec.card))
	plr:SetAttribute("BSGolfOrder", rec.order)
	plr:SetAttribute("BSGolfLabel", rec.label)
end

local function clearPlayer(plr: Player?)
	if not plr or plr.Parent == nil then return end
	for _, k in ipairs({ "BSGolfOn", "BSGolfHole", "BSGolfStroke", "BSGolfCard", "BSGolfOrder", "BSGolfLabel",
		"BSGolfParked", "BSGolfPro" }) do
		plr:SetAttribute(k, nil)
	end
	local char = plr.Character
	if char then
		for _, k in ipairs({ "BSGolfPose", "BSGolfPoseAt", "BSGolfChargeAt", "BSGolfP" }) do
			char:SetAttribute(k, nil)
		end
	end
end

function Golf:_syncBoard()
	local b = self.board
	if not b then return end
	local t = self.today
	b:SetAttribute("BSGolfBest", t.best)
	b:SetAttribute("BSGolfBestBy", t.bestBy)
	b:SetAttribute("BSGolfBestLabel", t.bestLabel)
	b:SetAttribute("BSGolfBestRel", t.bestRel)
	b:SetAttribute("BSGolfAces", t.aces)
	b:SetAttribute("BSGolfAceLast", t.aceLast)
	b:SetAttribute("BSGolfLast", t.last)
	b:SetAttribute("BSGolfLastLabel", t.lastLabel)
	b:SetAttribute("BSGolfLastRel", t.lastRel)
	local holes, n = {}, 0
	for _, rec in pairs(self.rounds) do
		n += 1
		if not table.find(holes, rec.hole) then table.insert(holes, rec.hole) end
	end
	table.sort(holes)
	b:SetAttribute("BSGolfOn", n)
	b:SetAttribute("BSGolfOnHoles", table.concat(holes, ", "))
end

function Golf:_nope(plr: Player, why: string, text: string?)
	self.it.effect:FireClient(plr, { fx = FX.GOLF_NOPE, why = why, text = text })
end

-- ═══════════════════════════════════════════════════════════════════════
-- REQUESTS (Interactables routes GOLF / GOLF_BALL here after its budget,
-- slot and act-length gates)
-- ═══════════════════════════════════════════════════════════════════════
function Golf:request(plr: Player, slot: number, act: string, req: any)
	if G().ENABLED == false then return end
	if typeof(req) ~= "table" then req = {} end
	-- GOLF v2 (2026-10-21): closed while the market is open (QUIT still works)
	if not (self.open and self.course) then
		if act == "quit" then
			local rec = self.rounds[plr.Name]
			if rec and rec.plr == plr then self:_abandon(rec, "quit") end
		elseif act == "take" or act == "address" or act == "use" then
			self:_nope(plr, "closed", "THE COURSE IS CLOSED. THE MARKET IS OPEN.")
		end
		return
	end
	if act == "take" or (act == "use" and req.kind == ID.GOLF) then
		self:_take(plr)
	elseif act == "address" or (act == "use" and req.kind == ID.GOLF_BALL) then
		self:_address(plr)
	elseif act == "charge" then
		self:_charge(plr)
	elseif act == "cancel" then
		local rec = self.rounds[plr.Name]
		if rec and rec.plr == plr then
			rec.chargeAt = nil
			if rec.addressed then self:_setPose(rec, "ADDRESS") end
		end
	elseif act == "leave" then
		local rec = self.rounds[plr.Name]
		if rec and rec.plr == plr then
			rec.addressed, rec.chargeAt = false, nil
			if not rec.rolling then self:_setPose(rec, "CARRY") end
		end
	elseif act == "stroke" then
		self:_stroke(plr, req)
	elseif act == "quit" then
		local rec = self.rounds[plr.Name]
		if rec and rec.plr == plr then self:_abandon(rec, "quit") end
	end
end

local function heldByBeat(plr: Player): boolean
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) or hum.Health <= 0 then return true end
	return (root :: BasePart).Anchored or hum.PlatformStand
end

function Golf:_take(plr: Player)
	local rack = self.rack
	if not rack or not rack.Parent then return end
	if not self.it:_near(plr, rack, ID.GOLF) then return end
	if not self.it:_cooled(plr, ID.GOLF) then return end
	local name = plr.Name
	local rec = self.rounds[name]
	if rec then
		-- already on the course: your putter back if you lost it
		if not self.it:_carries(plr, PUTTER) then self:_givePutter(plr, true) end
		return
	end
	if heldByBeat(plr) then return self:_nope(plr, "held") end
	local n = 0
	for _ in pairs(self.rounds) do n += 1 end
	if n >= (tonumber(G().MAX_GOLFERS) or 8) then
		return self:_nope(plr, "full", "COURSE FULL. TRY AFTER THE MEETING.")
	end
	-- the putter first: a full hotbar refuses it (Inventory's own toast) and no round starts
	if not self.it:_carries(plr, PUTTER) and not self:_givePutter(plr, true) then return end
	-- the ball's tint: the first free one
	local used = {}
	for _, other in pairs(self.rounds) do used[other.order] = true end
	local order = 1
	while used[order] and order < #GolfCourse.BALL_TINTS do order += 1 end
	rec = {
		name = name,
		label = plr.DisplayName,
		plr = plr,
		hole = 1,
		strokes = 0,
		card = {},
		order = order,
		lie = "FELT",
		rolling = nil,
		between = false,
		addressed = false,
		chargeAt = nil,
		lastStroke = -math.huge,
		lastActive = os.clock(),
		outSince = nil,
		startedAt = os.clock(),
	}
	self.rounds[name] = rec
	rec.ball = self:_makeBall(rec)
	self:_toTee(rec, 1)
	self:_setPose(rec, "CARRY")
	self:_syncBoard()
	studioLog("%s took a putter (ball %s), on tee 1", name, GolfCourse.TINT_NAMES[order] or "?")
end

function Golf:_toTee(rec: any, i: number)
	rec.hole = i
	rec.strokes = 0
	rec.lie = "FELT"
	rec.between = false
	rec.addressed, rec.chargeAt = false, nil
	local s = self:_teeSpot(i, rec)
	self:_putBall(rec, s[1], s[2], 0)
	self:_ensureBall(rec) -- GOLF v2: none while parked; made when the course opens
	self:_showBall(rec, true)
	self:_syncPlayer(rec)
	self:_syncBoard()
end

local function flatDist(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function Golf:_rootOf(plr: Player): BasePart?
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Golf:_address(plr: Player)
	local rec = self.rounds[plr.Name]
	if not rec or rec.plr ~= plr then return self:_nope(plr, "noround") end
	if rec.rolling or rec.between then return self:_nope(plr, "rolling") end
	local root = self:_rootOf(plr)
	if not root or not rec.ball then return end
	local dist = flatDist(root.Position, rec.ball.Position)
	if dist > (tonumber(G().ADDRESS_DIST) or 5) + 1.5 then return self:_nope(plr, "far") end
	if heldByBeat(plr) then return self:_nope(plr, "held") end
	if not self:_handPutter(plr) then return self:_nope(plr, "noputter") end
	rec.addressed = true
	rec.chargeAt = nil
	rec.lastActive = os.clock()
	self:_setPose(rec, "ADDRESS")
	local h = GolfCourse.HOLES[rec.hole]
	-- GOLF v2 (2026-10-21): world points from the hole's own frame; `aim` is a
	-- WORLD yaw (the client's camera and stance), `rot` the hole's turn
	local ballAt = GolfCourse.at(rec.hole, rec.pos[1], rec.pos[2], 0)
	self.it.effect:FireClient(plr, {
		fx = FX.GOLF_READY,
		hole = rec.hole,
		par = h.par,
		name = h.name,
		stroke = rec.strokes + 1,
		u = rec.pos[1],
		v = rec.pos[2],
		ball = ballAt,
		ballPart = rec.ball,
		cup = GolfCourse.at(rec.hole, h.cup[1], h.cup[2], 0),
		aim = GolfCourse.yawToWorld(rec.hole, GolfCourse.yawOf(h.cup[1] - rec.pos[1], h.cup[2] - rec.pos[2])),
		rot = GolfCourse.rotOf(rec.hole),
		lie = rec.lie,
		cap = if rec.lie == "PIT" then K("PHYS", "SHRED_POWER") else 1,
	})
end

function Golf:_charge(plr: Player)
	local rec = self.rounds[plr.Name]
	if not rec or rec.plr ~= plr or not rec.addressed or rec.rolling or rec.between then return end
	rec.chargeAt = os.clock()
	rec.lastActive = os.clock()
	self:_setPose(rec, "CHARGE", { BSGolfChargeAt = serverNow() })
end

local function finiteNum(x: any, lim: number): number?
	if typeof(x) ~= "number" or x ~= x or x == math.huge or x == -math.huge or math.abs(x) > lim then return nil end
	return x
end

function Golf:_stroke(plr: Player, req: any)
	local rec = self.rounds[plr.Name]
	if not rec or rec.plr ~= plr then return end
	local now = os.clock()
	local t0 = rec.chargeAt
	rec.chargeAt = nil
	if not t0 then return end
	if not rec.addressed or rec.rolling or rec.between then return end
	if now - rec.lastStroke < R("STROKE_FLOOR", 0.4) then return end
	local root = self:_rootOf(plr)
	if not root or not rec.ball then return end
	-- your own ball, from where you stand at it (6 studs is refused)
	if flatDist(root.Position, rec.ball.Position) > (tonumber(G().ADDRESS_DIST) or 5) + 0.5 then
		rec.addressed = false
		return self:_nope(plr, "far")
	end
	local aim = finiteNum(req.aim, 1e4)
	if not aim then return end
	local served = now - t0
	local held = GolfCourse.hold(req.held, served)
	if not GolfCourse.isStroke(held) then
		self:_setPose(rec, "ADDRESS")
		return -- a tap is no stroke (still over the ball)
	end
	local p = GolfCourse.power(held)
	if rec.lie == "PIT" then p *= K("PHYS", "SHRED_POWER") end

	-- contact: the player's release, not the network, decides where the blades are
	local nowS = serverNow()
	local at = finiteNum(req.at, 1e12) or nowS
	local S = G().SWING or {}
	local T0 = math.clamp(at, nowS - (tonumber(S.LAG_MAX) or 0.25), nowS) + (tonumber(S.DOWNSWING) or 0.16)
	local seed = self.rng:NextInteger(1, 2147483646)
	local rnd = GolfCourse.rng(seed)
	-- GOLF v2 (2026-10-21): the client aims in world yaw; the sim is in the hole's frame
	local yaw, s0 = GolfCourse.noisy(GolfCourse.yawToLocal(rec.hole, aim), p, rnd)
	local res = GolfCourse.simulate(rec.hole, rec.pos, yaw, s0, T0, rnd)
	rec.res = res -- GOLF v2: settled at once if the bell closes the course mid-roll

	rec.strokes += 1
	rec.lastStroke = now
	rec.lastActive = now
	rec.addressed = false
	self.token += 1
	local token = self.token
	rec.rolling = token
	self:_showBall(rec, false) -- a local copy rolls on every client
	self:_syncPlayer(rec)
	self:_setPose(rec, "STRIKE", { BSGolfP = p })
	self.it:_fire(FX.GOLF_STROKE, {
		who = rec.name,
		label = rec.label,
		hole = rec.hole,
		stroke = rec.strokes,
		order = rec.order,
		t0 = T0,
		pts = res.pts,
		ev = res.ev,
		rest = res.rest,
		outcome = res.outcome,
		lip = res.lip,
		dur = res.t,
		p = p,
		yaw = yaw,
		from = { rec.pos[1], rec.pos[2] },
	})
	studioLog("%s hole %d stroke %d: held %.3f (client %s, server %.3f) p %.2f aim %.1f -> %.1f deg, s0 %.2f, seed %d -> %s at (%.2f, %.2f) in %.2fs",
		rec.name, rec.hole, rec.strokes, held, tostring(req.held), served, p, math.deg(aim), math.deg(yaw), s0, seed,
		res.outcome, res.rest[1], res.rest[2], res.t)

	local wait = math.max(T0 + res.t - serverNow(), 0) + 0.1
	task.delay(wait, function()
		if rec.rolling ~= token or self.rounds[rec.name] ~= rec then return end
		local ok, err = pcall(function() self:_landed(rec, res) end)
		if not ok then warn("[Golf] landed: " .. tostring(err)) end
	end)
end

-- the roll is over: holed, at rest, or capped
function Golf:_landed(rec: any, res: any)
	rec.rolling = nil
	local i = rec.hole
	local h = GolfCourse.HOLES[i]
	local capAt = h.par + R("CAP_OVER_PAR", 3)
	if res.outcome == "IN" then
		rec.card[i] = rec.strokes
		self:_holed(rec, false)
		return
	end
	-- at rest: the ball shows where it stopped
	local n = #res.pts
	local hh = if n >= 3 then res.pts[n] else 0
	self:_putBall(rec, res.rest[1], res.rest[2], hh)
	rec.lie = if res.outcome == "PIT" then "PIT" else "FELT"
	self:_showBall(rec, true)
	if rec.strokes >= capAt then
		rec.card[i] = capAt
		self:_holed(rec, true)
		return
	end
	self:_setPose(rec, GolfCourse.restPose(i, res))
	self:_syncPlayer(rec)
end

-- a hole is done: the word, the luck, the next tee
function Golf:_holed(rec: any, capped: boolean)
	local i = rec.hole
	local h = GolfCourse.HOLES[i]
	local score = rec.card[i]
	local word = GolfCourse.scoreWord(score, h.par, capped)
	local strokes, par, thru = GolfCourse.cardTotals(rec.card)
	local rel = strokes - par
	local luck, noLuck = 0, nil
	if word == "HOLE IN ONE" and not rec.dev then -- TESTER (2026-10-18): a dev round counts nothing
		self.today.aces += 1
		self.today.aceLast = ("%s · %s"):format(string.upper(rec.label), h.name)
		luck, noLuck = self:_luck(rec.name, tonumber((G().LUCK or {}).HOLE_IN_ONE) or 15)
	end
	rec.between = true
	rec.addressed, rec.chargeAt = false, nil
	if capped then self:_showBall(rec, false) end
	local pose = if word == "HOLE IN ONE" then "ACE"
		elseif capped then "MISS"
		elseif score - h.par >= 1 then "MISS"
		else "MAKE"
	self:_setPose(rec, pose)
	self:_syncPlayer(rec)
	self:_syncBoard()
	local cupAt = GolfCourse.at(i, h.cup[1], h.cup[2], 0, GolfCourse.K(nil, "FELT_Y"))
	self.it:_fire(FX.GOLF_HOLED, {
		who = rec.name,
		label = rec.label,
		hole = i,
		name = h.name,
		villain = h.villain,
		par = h.par,
		strokes = score,
		word = word,
		gold = GolfCourse.wordGold(word) and not capped,
		capped = capped,
		rel = rel,
		thru = thru,
		luck = luck,
		noLuck = noLuck,
		cup = cupAt,
	})
	studioLog("%s holed %d (%s) in %d: %s, round %s thru %d%s", rec.name, i, h.name, score, word,
		GolfCourse.relLabel(rel), thru, if luck > 0 then (", luck +%ds"):format(luck) else "")
	task.delay(R("NEXT_TEE_DELAY", 2.0), function()
		if self.rounds[rec.name] ~= rec or not rec.between then return end
		if i >= #GolfCourse.HOLES then
			self:_finish(rec)
		else
			self:_toTee(rec, i + 1)
			self:_setPose(rec, "CARRY")
		end
	end)
end

-- after hole 5: the round card, the board, the ball return, the putter back
function Golf:_finish(rec: any)
	local strokes = GolfCourse.cardTotals(rec.card)
	local rel = strokes - GolfCourse.PAR_TOTAL
	local t = self.today
	-- TESTER (2026-10-18): a dev round (the panel's START AT HOLE n, SKIP or
	-- RESET) never reaches the board and pays no luck
	local isBest = not rec.dev and (t.best == 0 or strokes < t.best) -- ties go to whoever set it first
	if isBest then
		t.best, t.bestBy, t.bestLabel, t.bestRel = strokes, rec.name, rec.label, rel
	end
	if not rec.dev then t.last, t.lastLabel, t.lastRel = strokes, rec.label, rel end
	local luck, noLuck = 0, nil
	if rec.dev then
		noLuck = "dev"
	elseif rel < 0 then
		luck, noLuck = self:_luck(rec.name, tonumber((G().LUCK or {}).UNDER_PAR) or 10)
	end
	self.rounds[rec.name] = nil
	self:_syncBoard()
	self.it:_fire(FX.GOLF_ROUND, {
		who = rec.name,
		label = rec.label,
		strokes = strokes,
		rel = rel,
		best = t.best,
		bestLabel = t.bestLabel,
		isBest = isBest,
		luck = luck,
		noLuck = noLuck,
		card = GolfCourse.cardString(rec.card),
		returnAt = GolfCourse.at(GolfCourse.RETURN_HOLE, GolfCourse.RETURN[1], GolfCourse.RETURN[2], 0, 1.0),
	})
	studioLog("%s finished: %d (%s)%s%s", rec.name, strokes, GolfCourse.roundTitle(rel), if isBest then ", best today" else "",
		if luck > 0 then (", luck +%ds"):format(luck) else "")
	-- the ball drops through the INTERNAL MAIL slot
	local ball = rec.ball
	if ball and ball.Parent then
		self:_showBall(rec, true)
		ball:SetAttribute("BSGolfOwner", nil)
		-- (2026-10-22): renamed for its last 1.2 s, so a round started at once
		-- never finds two Ball_<name> parts (the clients look it up by name)
		ball.Name = "BallDrop_" .. rec.name
		ball.CFrame = CFrame.new(GolfCourse.at(GolfCourse.RETURN_HOLE, GolfCourse.RETURN[1], GolfCourse.RETURN[2], 0, 1.05))
		task.delay(1.2, function() if ball.Parent then ball:Destroy() end end)
	end
	local plr = rec.plr
	if plr and plr.Parent then
		-- the card stays up (BSGolfOn) until the putter goes back
		self:_setPose(rec, "CARRY")
	end
	task.delay(R("PUTTER_BACK_DELAY", 3), function()
		if self.rounds[rec.name] then return end -- a new round started meanwhile: keep the putter
		if plr and plr.Parent then
			self:_takePutterBack(plr)
			clearPlayer(plr)
		end
	end)
end

-- a round abandoned: the ball and putter go, nothing is posted
function Golf:_abandon(rec: any, why: string)
	if self.rounds[rec.name] ~= rec then return end
	self.rounds[rec.name] = nil
	rec.rolling = nil
	if rec.ball then rec.ball:Destroy() end
	local plr = rec.plr
	if plr and plr.Parent then
		self:_takePutterBack(plr)
		clearPlayer(plr)
		if why ~= "closed" then
			local inv = self.it.inventory
			if inv and inv.toast then
				pcall(inv.toast, plr, "ROUND ABANDONED.", "NOBODY SAW.")
			end
		end
	end
	self.it:_fire(FX.GOLF_QUIT, { who = rec.name, label = rec.label, why = why })
	self:_syncBoard()
	studioLog("%s's round abandoned (%s)", rec.name, why)
end

-- GOLF v2 (2026-10-21): the holes are spread out, so "left the course" is
-- the flat distance from the footprint of the hole your ball is on
local function outside(pos: Vector3, hole: number?): number
	return GolfCourse.holeDistXZ(hole or 1, pos.X, pos.Z)
end
Golf._outside = outside

function Golf:_watch()
	if not self.open then return end -- GOLF v2: parked rounds wait; no timers while trading
	local now = os.clock()
	for name, rec in pairs(self.rounds) do
		local plr = rec.plr
		if not plr or plr.Parent == nil then
			self.rounds[name] = nil
			if rec.ball then rec.ball:Destroy() end
			continue
		end
		if not rec.rolling and now - rec.lastActive > R("IDLE_ABANDON", 180) then
			self:_abandon(rec, "idle")
			continue
		end
		local root = self:_rootOf(plr)
		if root then
			if outside(root.Position, rec.hole) > R("LEAVE_DIST", 30) then
				rec.outSince = rec.outSince or now
				if now - rec.outSince > R("LEAVE_GRACE", 15) then
					self:_abandon(rec, "left")
				end
			else
				rec.outSince = nil
			end
		end
	end
end

--[[
	The luck nudge (GOLF.LUCK): `base` seconds, halved for every lucky
	grant this player had inside WINDOW, nothing under MIN_GRANT. Only
	while TRADING, only with the hoop's handler wired, only with ENABLED.
	Returns (seconds, why-not).
]]
-- GOLF v2 (2026-10-21): is a run going (a next trading day to bank luck for)
function Golf:_runLive(): boolean
	local r = self.it.round
	if not r then return false end
	local ok, on = pcall(function() return r.running == true end)
	return ok and on == true
end

function Golf:_luck(who: string, base: number): (number, string?)
	local L = G().LUCK or {}
	if L.ENABLED ~= true then return 0, "off" end
	if not Players:FindFirstChild(who) then return 0, "gone" end
	-- GOLF v2 (2026-10-21): golf is closed while TRADING now, so luck earned
	-- between days is banked and paid at the next bell ("bell"); with no run
	-- going (the lobby, the menu place) there is no bell to pay it at
	local live = self.it:_tradingLive()
	if not live and not self:_runLive() then return 0, "offclock" end
	local handler = self.it._luckHandler
	if not handler then return 0, "unwired" end
	local now = os.clock()
	local log = self.luckLog[who] or {}
	for k = #log, 1, -1 do
		if now - log[k] > (tonumber(L.WINDOW) or 300) then table.remove(log, k) end
	end
	self.luckLog[who] = log
	local seconds = math.floor(base * (tonumber(L.DECAY) or 0.5) ^ #log + 0.5)
	if seconds < (tonumber(L.MIN_GRANT) or 3) then return 0, "cooldown" end
	if not live then
		self.bankedLuck[who] = (self.bankedLuck[who] or 0) + seconds
		table.insert(log, now)
		return seconds, "bell"
	end
	local ok, err = pcall(handler, seconds)
	if not ok then
		warn("[Golf] luck handler: " .. tostring(err))
		return 0, "unwired"
	end
	table.insert(log, now)
	return seconds, nil
end

-- ═══════════════════════════════════════════════════════════════════════
-- THE DAY AND THE PLAYERS
-- ═══════════════════════════════════════════════════════════════════════
--[[
	GOLF v2 (2026-10-21): the phase opens or closes the course (GolfCourse.
	openIn). TODAY's board now starts again with a new RUN (day 1's PREP:
	`payload.newRun`, or the round's own day), not every PREP: a round now
	spans the intermissions, and PREP is one of them. The bell pays the
	luck banked between days.
]]
function Golf:onPhase(phase: string, payload: any?)
	if phase == Config.PHASE.PREP then
		local newRun = typeof(payload) == "table" and payload.newRun == true
		if not newRun and typeof(payload) ~= "table" then
			local r = self.it.round
			local okD, day = pcall(function() return r and r.day end)
			newRun = okD and day == 1
		end
		if newRun then
			self.today = { best = 0, bestBy = "", bestLabel = "", bestRel = 0, aces = 0, aceLast = "", last = 0, lastLabel = "", lastRel = 0 }
			self:_syncBoard()
		end
	end
	if phase == Config.PHASE.TRADING then
		local okB, err = pcall(function() self:_payBanked() end)
		if not okB then warn("[Golf] banked luck: " .. tostring(err)) end
	end
	if G().ENABLED ~= false then
		self:_setOpen(openIn(phase), phase)
	end
end

-- GOLF v2 (2026-10-21): the luck golfers earned between days, at the bell
function Golf:_payBanked()
	local handler = self.it._luckHandler
	local paid = self.bankedLuck
	self.bankedLuck = {}
	if not handler then return end
	for who, s in pairs(paid) do
		if s > 0 and Players:FindFirstChild(who) then
			local ok, err = pcall(handler, s)
			if ok then
				studioLog("%s: banked luck +%ds paid at the bell", who, s)
			else
				warn("[Golf] luck handler: " .. tostring(err))
			end
		end
	end
end

--[[
	GOLF v2 (2026-10-21): OPEN / CLOSE. Open builds the course and puts every
	parked ball back; close parks every round (a roll in flight is settled at
	once from its known result), takes the putters back and destroys the
	course: no felt, no balls, no movers left. Tests and the dev panel call
	it directly with a reason.
]]
function Golf:_setOpen(open: boolean, why: string?)
	-- PRELIVE (2026-10-22): never built where nobody can reach it (a live MENU)
	if open and not floorHere() then open = false end
	if open == self.open and ((open and self.course ~= nil) or (not open and self.course == nil)) then return end
	self.open = open
	if open then
		self:_buildCourse()
		local all = {}
		for _, rec in pairs(self.rounds) do table.insert(all, rec) end
		for _, rec in ipairs(all) do
			if rec.parked then
				local ok, err = pcall(function() self:_unpark(rec) end)
				if not ok then warn("[Golf] unpark: " .. tostring(err)) end
			end
		end
	else
		local all = {}
		for _, rec in pairs(self.rounds) do table.insert(all, rec) end
		for _, rec in ipairs(all) do
			local ok, err = pcall(function() self:_park(rec) end)
			if not ok then warn("[Golf] park: " .. tostring(err)) end
		end
		self:_destroyCourse()
	end
	self:_syncBoard()
	studioLog("the course is %s (%s)", if open then "OPEN" else "CLOSED", tostring(why))
end

function Golf:_buildCourse()
	local ok, model, report = pcall(Build.build)
	if ok then
		self.course = model
		self.board = model:FindFirstChild("GLF_Board", true)
		self.rack = model:FindFirstChild("GLF_ProShop", true)
		studioLog("%s", tostring(report))
	else
		self.course, self.board, self.rack = nil, nil, nil
		warn("[Golf] the course failed to build: " .. tostring(model))
	end
end

function Golf:_destroyCourse()
	if self.course then self.course:Destroy() end
	-- and any stray copy (an Edit build saved by mistake, a second boot)
	local stray = Build.find()
	if stray then stray:Destroy() end
	self.course, self.board, self.rack = nil, nil, nil
end

-- the bell: this round waits where it is
function Golf:_park(rec: any)
	if rec.parked or self.rounds[rec.name] ~= rec then return end
	rec.parked = true
	rec.addressed, rec.chargeAt = false, nil
	if rec.rolling and rec.res then
		-- the stroke is known: settle it now (it counts, holed or not)
		local res = rec.res
		rec.rolling = nil
		local ok, err = pcall(function() self:_landed(rec, res) end)
		if not ok then warn("[Golf] park landed: " .. tostring(err)) end
	end
	rec.rolling = nil
	if rec.ball then rec.ball:Destroy() end
	rec.ball, rec.vis = nil, nil
	local plr = rec.plr
	if plr and plr.Parent then
		self:_takePutterBack(plr)
		local char = plr.Character
		if char then
			for _, k in ipairs({ "BSGolfPose", "BSGolfPoseAt", "BSGolfChargeAt", "BSGolfP" }) do char:SetAttribute(k, nil) end
		end
		self:_syncPlayer(rec)
	end
	-- THE FIRM's push (GolfShot puts it on the phone: GOLF_QUIT, why "parked")
	self.it:_fire(FX.GOLF_QUIT, { who = rec.name, label = rec.label, why = "parked", hole = rec.hole,
		where = GolfCourse.HOLES[rec.hole] and GolfCourse.HOLES[rec.hole].where })
	studioLog("%s's round parked on hole %d at (%.2f, %.2f)", rec.name, rec.hole, rec.pos[1], rec.pos[2])
end

-- the course is back: the ball where it was, the card up again
function Golf:_unpark(rec: any)
	if not rec.parked then return end
	rec.parked = nil
	rec.lastActive = os.clock()
	rec.outSince = nil
	self:_ensureBall(rec)
	self:_showBall(rec, not rec.between)
	self:_syncPlayer(rec)
	self:_setPose(rec, "CARRY")
	local plr = rec.plr
	local h = GolfCourse.HOLES[rec.hole]
	if plr and plr.Parent then
		local inv = self.it.inventory
		if inv and inv.toast then
			pcall(inv.toast, plr, "THE COURSE IS OPEN.",
				("YOUR BALL IS ON HOLE %d, %s."):format(rec.hole, tostring(h and h.where or "WHERE YOU LEFT IT")))
		end
	end
end

function Golf:onPlayerRemoving(plr: Player)
	local rec = self.rounds[plr.Name]
	if rec then
		self.rounds[plr.Name] = nil
		rec.rolling = nil
		if rec.ball then rec.ball:Destroy() end
		self.it:_fire(FX.GOLF_QUIT, { who = rec.name, label = rec.label, why = "gone" })
		self:_syncBoard()
	end
	-- (the luck log stays, keyed on the name: rejoining does not reset the decay)
end

-- probes and tests: the rounds as plain data
function Golf:list(): { any }
	local out = {}
	for _, rec in pairs(self.rounds) do
		table.insert(out, {
			name = rec.name, label = rec.label, hole = rec.hole, strokes = rec.strokes,
			card = GolfCourse.cardString(rec.card), pos = { rec.pos[1], rec.pos[2] }, lie = rec.lie,
			rolling = rec.rolling ~= nil, between = rec.between, addressed = rec.addressed, order = rec.order,
			ball = rec.ball, dev = rec.dev == true, -- TESTER (2026-10-18)
		})
	end
	table.sort(out, function(a, b) return a.order < b.order end)
	return out
end

-- tests (Studio): the live record of a player
function Golf:_rec(name: string): any
	return self.rounds[name]
end

--[[
	TESTER (2026-10-18): the dev panel's golf rows (Dev/Tester, after
	DevPanel's authorisation). Every round they start or touch is marked
	`dev`: it never reaches the board and pays no luck (_holed, _finish).
]]
-- start a round on hole `hole` (1..5) wherever you stand: the rack's reach
-- and cooldown are skipped; a round you already have ends quietly first
function Golf:devStart(plr: Player, hole: number): (boolean, string)
	if G().ENABLED == false then return false, "GOLF.ENABLED is false" end
	if not (self.open and self.course) then
		return false, "the course is closed in this phase (it is out between trading days and in the lobby)"
	end
	hole = math.clamp(math.floor(tonumber(hole) or 1), 1, #GolfCourse.HOLES)
	local old = self.rounds[plr.Name]
	if old then self:_abandon(old, "closed") end
	if heldByBeat(plr) then return false, "your body is held by a beat (seated, anchored, ragdolled?)" end
	if not self.it:_carries(plr, PUTTER) and not self:_givePutter(plr, true) then
		return false, "no room for the putter (hotbar and bag full?)"
	end
	local used = {}
	for _, other in pairs(self.rounds) do used[other.order] = true end
	local order = 1
	while used[order] and order < #GolfCourse.BALL_TINTS do order += 1 end
	local rec = {
		name = plr.Name, label = plr.DisplayName, plr = plr, hole = hole, strokes = 0, card = {},
		order = order, lie = "FELT", rolling = nil, between = false, addressed = false, chargeAt = nil,
		lastStroke = -math.huge, lastActive = os.clock(), outSince = nil, startedAt = os.clock(),
		dev = true,
	}
	self.rounds[plr.Name] = rec
	rec.ball = self:_makeBall(rec)
	self:_toTee(rec, hole)
	self:_setPose(rec, "CARRY")
	self:_syncBoard()
	studioLog("%s: a DEV round on tee %d", plr.Name, hole)
	return true, ("Hole %d (%s), par %d. Your ball is on the tee. DEV round: no board, no luck."):format(
		hole, GolfCourse.HOLES[hole].name, GolfCourse.HOLES[hole].par)
end

-- the next hole now (the current one is left blank on the card); after hole 5, the round card
function Golf:devSkip(plr: Player): (boolean, string)
	local rec = self.rounds[plr.Name]
	if not rec or rec.plr ~= plr then return false, "you are not on the course" end
	rec.dev = true
	rec.rolling, rec.between = nil, false -- a roll or a next-tee delay in flight is forgotten
	rec.addressed, rec.chargeAt = false, nil
	if rec.hole >= #GolfCourse.HOLES then
		self:_finish(rec)
		return true, "That was the last hole: the round card. DEV round: nothing posted."
	end
	self:_toTee(rec, rec.hole + 1)
	self:_setPose(rec, "CARRY")
	return true, ("On to hole %d (%s). DEV round."):format(rec.hole, GolfCourse.HOLES[rec.hole].name)
end

-- your ball back on this hole's tee, strokes 0
function Golf:devReset(plr: Player): (boolean, string)
	local rec = self.rounds[plr.Name]
	if not rec or rec.plr ~= plr then return false, "you are not on the course" end
	rec.dev = true
	rec.rolling, rec.between = nil, false
	rec.card[rec.hole] = nil
	self:_toTee(rec, rec.hole)
	self:_setPose(rec, "CARRY")
	return true, ("Your ball is back on tee %d, 0 strokes. DEV round."):format(rec.hole)
end

-- tests (Studio): put a player's ball somewhere on a hole, at rest
function Golf:devPlace(name: string, hole: number, u: number, v: number, strokes: number?)
	local rec = self.rounds[name]
	if not rec then return false end
	self:_ensureBall(rec)
	rec.hole = hole
	rec.strokes = strokes or rec.strokes
	rec.lie = "FELT"
	rec.rolling, rec.between = nil, false
	self:_putBall(rec, u, v, 0)
	self:_showBall(rec, true)
	self:_syncPlayer(rec)
	return true
end

function Golf:destroy()
	for _, c in ipairs(self.conns) do c:Disconnect() end
	table.clear(self.conns)
end

return Golf
