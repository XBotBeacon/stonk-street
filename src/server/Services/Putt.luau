--!strict
--[[
	Putt — PUTT (2026-10-15; docs/PUTT_2026-10-15.md). The putting green at
	its owner's desk takes putts. The owner: "golf works in a similar way" to
	the basketball.

	Wardrobe places THE PUTTING GREEN (a $22,000 `floor` cosmetic) in
	Workspace.BS_DeskProps and, since PUTT, leaves it at the desk when its
	owner stands up. This module adopts every green that lands there:

	  * it frees the green's own ball (unwelded and anchored, so it can be
	    moved to a tee), tags the model as an interactable (Defs.TAG, kind
	    PUTT), and Interact.client builds the PUTT prompt (E) on the felt
	    from Defs.PROMPTS like every other toy;
	  * "use" (the prompt): you step up to the ball. One putter at a time per
	    green; the putter alone gets FX.PUTT_READY and the meter;
	  * "charge" / "putt" (held) / "cancel" / "leave": the hoop's two-remote
	    hold. The server times the gap between "charge" and "putt" and takes
	    the client's `held` only within HOLD_SLACK of it (Defs.puttHold);
	  * the roll: Defs.puttOutcome with a server Random, FX.PUTT_ROLL to
	    everyone (each client draws Defs.puttPath with the same seed), the
	    green's ball hidden while a local copy rolls;
	  * a make scores ONCE, when the ball is over the cup: the desk's streak
	    (per owner, per day, the floating "3 IN A ROW"), and, behind
	    Config.INTERACT.PUTT.LUCK.ENABLED, a very small luck nudge through
	    the hoop's own Fortune.addLuck handler;
	  * the ball is back on the tee about 2 s after the strike (one tee
	    further back for every make in a row; the first after a miss).

	Safe mid-putt: every timer checks the green is still the one it struck
	(a green removed or replaced is `dead`), and a putter who leaves is
	forgotten. Interactables owns this (`it.putt`) and routes kind PUTT here;
	this module touches nothing else in it but its validation gates.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Defs = require(Shared:WaitForChild("InteractDefs"))

local ID = Defs.ID
local FX = Defs.FX

local PROP_FOLDER = "BS_DeskProps"   -- Wardrobe's
local GREEN_ID = "PUTTING_GREEN"
local ATTR_STREAK = "BSPuttStreak"   -- on the model: the desk's makes in a row today
local ATTR_PLACE = "BSPuttPlace"     -- on the model: "DESK 3" / "CORNER OFFICE"

local function P(): any
	return (Config.INTERACT :: any).PUTT or {}
end

local Putt = {}
Putt.__index = Putt

-- ── the green's parts (the Blender mesh WRD_PUTTING_GREEN_*, or the Parts
-- fallback in Wardrobe: Felt / Cup / Ball) ──
local function named(m: Instance, suffixes: { string }): BasePart?
	for _, suf in ipairs(suffixes) do
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and (d.Name == suf or d.Name:sub(-(#suf + 1)) == "_" .. suf) then
				return d
			end
		end
	end
	return nil
end

-- half the world-axis extents of a (possibly rotated) part
local function halfExtents(p: BasePart): Vector3
	local cf, s = p.CFrame, p.Size / 2
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	return Vector3.new(
		math.abs(x.X) * s.X + math.abs(y.X) * s.Y + math.abs(z.X) * s.Z,
		math.abs(x.Y) * s.X + math.abs(y.Y) * s.Y + math.abs(z.Y) * s.Z,
		math.abs(x.Z) * s.X + math.abs(y.Z) * s.Y + math.abs(z.Z) * s.Z)
end

local function corners(p: BasePart): { Vector3 }
	local out = {}
	local s = p.Size / 2
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				table.insert(out, (p.CFrame * CFrame.new(sx * s.X, sy * s.Y, sz * s.Z)).Position)
			end
		end
	end
	return out
end

function Putt.new(interact: any)
	local self = setmetatable({}, Putt)
	self.it = interact
	self.greens = {} :: { [number]: any }         -- slot -> green record
	self.stationSlot = {} :: { [string]: number } -- station name -> slot (stable for the session)
	self.nextSlot = 0
	self.addr = {} :: { [string]: any }           -- Player.Name -> the green they are over
	self.chargeAt = {} :: { [string]: number }    -- Player.Name -> os.clock() of "charge"
	self.lastPutt = {} :: { [string]: number }
	self.streaks = {} :: { [string]: number }     -- owner key -> makes in a row today
	self.luckLog = {} :: { [string]: { number } } -- Player.Name -> lucky putts in WINDOW
	self.rng = Random.new()
	self.token = 0
	self.conns = {} :: { RBXScriptConnection }
	if P().ENABLED ~= false then
		self:_watch()
		self:_startSeatGuard() -- (2026-10-21)
	end
	return self
end

--[[
	(2026-10-21) THE SEAT GUARD. The owner, on her phone at the QUALITY
	ASSURANCE green: tapping to putt "kept making her sit in / ride the
	chair". A desk green sits on the floor right beside the desk's swivel
	chair, whose CHR_VehicleSeat (2.2 x 2.2, CanTouch) seats anyone whose
	body brushes it; a phone's thumbstick lining up a putt brushes it all
	the time, and a VehicleSeat then drives with that same thumbstick.

	While a player is PUTTING (over a ball: addressed / charging), holding a
	putter, or standing on a green's footprint (+GREEN_PAD), every empty
	seat within RADIUS of them is Disabled (the server's own property, so a
	touch cannot seat them), marked BSPuttGuard, and given back the moment
	nobody guarded is near. An occupied seat is never touched (Disabling it
	would throw its sitter out), nor one that something else had disabled.
	Pressing PUTT while seated stands you up first (SeatSafe).
	Config.INTERACT.PUTT.SEAT_GUARD (ON, RADIUS, GREEN_PAD, HZ).
]]
local function SG(): any
	return P().SEAT_GUARD or {}
end

-- pure: does this player's state guard the seats near them?
function Putt.guards(info: any): boolean
	if info.seated then return false end
	return info.addressed == true or info.holdingPutter == true or info.onGreen == true
end

function Putt:_guardInfo(plr: Player): (any, BasePart?)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and root and hum and hum.Health > 0) then return { seated = true }, nil end
	local info = { seated = hum.SeatPart ~= nil, addressed = false, holdingPutter = false, onGreen = false }
	local rec = self.addr[plr.Name]
	if rec and self:_alive(rec) and rec.addr and rec.addr.who == plr.Name then info.addressed = true end
	local tool = char:FindFirstChildOfClass("Tool")
	if tool and (tool.Name == "GOLF_PUTTER" or tool:GetAttribute("BSGolfPutterFrom") ~= nil) then
		info.holdingPutter = true
	end
	-- PAPER TOSS (2026-10-22): a memo in the hand (Services/PaperToss sets BSSeatGuard) guards too
	if char:GetAttribute("BSSeatGuard") == true then info.holdingPutter = true end
	local pad = tonumber(SG().GREEN_PAD) or 1.5
	for _, g in pairs(self.greens) do
		if self:_alive(g) then
			local ok, cf, size = pcall(function() return g.model:GetBoundingBox() end)
			if ok then
				local rel = (cf :: CFrame):PointToObjectSpace(root.Position)
				local half = (size :: Vector3) / 2
				if math.abs(rel.X) <= half.X + pad and math.abs(rel.Z) <= half.Z + pad and math.abs(rel.Y) <= half.Y + 5 then
					info.onGreen = true
					break
				end
			end
		end
	end
	return info, root
end

function Putt:_seatList(): { Instance }
	if not self.seats then
		self.seats = {} :: { [Instance]: boolean }
		local function add(d: Instance)
			if d:IsA("Seat") or d:IsA("VehicleSeat") then self.seats[d] = true end
		end
		for _, d in ipairs(Workspace:GetDescendants()) do add(d) end
		table.insert(self.conns, Workspace.DescendantAdded:Connect(add))
		table.insert(self.conns, Workspace.DescendantRemoving:Connect(function(d)
			self.seats[d] = nil
			if self.guarded then self.guarded[d] = nil end -- PRELIVE (2026-10-22)
		end))
	end
	local out = {}
	for s in pairs(self.seats) do table.insert(out, s) end
	return out
end

function Putt:_guardTick()
	local radius = tonumber(SG().RADIUS) or 5
	local guards: { Vector3 } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local info, root = self:_guardInfo(plr)
		if root and Putt.guards(info) then table.insert(guards, root.Position) end
	end
	-- PRELIVE (2026-10-22): the early-out. Nobody putting and no seat of ours
	-- still disabled: nothing to do this tick (was every seat, 5 Hz, always)
	self.guarded = self.guarded or {}
	if #guards == 0 and next(self.guarded) == nil then return end
	for _, s in ipairs(self:_seatList()) do
		local seat = s :: any
		if not seat.Parent then
			self.guarded[seat] = nil
		end
		if seat.Parent then
			local want = false
			if seat.Occupant == nil then
				for _, at in ipairs(guards) do
					-- (2026-10-22): flat distance; the root stands ~4 above a sunk
					-- CHR_VehicleSeat, so the QA green's chair (4.7 across) measured 6.1
					local d = seat.Position - at
					if Vector3.new(d.X, 0, d.Z).Magnitude <= radius and math.abs(d.Y) <= 6 then want = true break end
				end
			end
			local ours = seat:GetAttribute("BSPuttGuard") == true
			if want and not ours and not seat.Disabled then
				seat:SetAttribute("BSPuttGuard", true)
				seat.Disabled = true
				self.guarded[seat] = true
			elseif not want and ours then
				seat:SetAttribute("BSPuttGuard", nil)
				seat.Disabled = false
				self.guarded[seat] = nil
			elseif ours then
				self.guarded[seat] = true -- (one disabled before this tick knew it)
			end
		end
	end
end

function Putt:_startSeatGuard()
	if SG().ON == false then return end
	local acc = 0
	local step = 1 / math.max(tonumber(SG().HZ) or 5, 1)
	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < step then return end
		acc = 0
		local ok, err = pcall(self._guardTick, self)
		if not ok and not self.guardWarned then
			self.guardWarned = true
			warn("[Putt] seat guard: " .. tostring(err))
		end
	end))
end

-- ── adopting the greens ──
function Putt:_watch()
	local function watchFolder(f: Instance)
		for _, c in ipairs(f:GetChildren()) do task.defer(function() self:_adopt(c) end) end
		table.insert(self.conns, f.ChildAdded:Connect(function(c) task.defer(function() self:_adopt(c) end) end))
		table.insert(self.conns, f.ChildRemoved:Connect(function(c) self:_drop(c) end))
	end
	local f = Workspace:FindFirstChild(PROP_FOLDER)
	if f then
		watchFolder(f)
	else
		local conn: RBXScriptConnection? = nil
		conn = Workspace.ChildAdded:Connect(function(c)
			if c.Name == PROP_FOLDER and c:IsA("Folder") then
				if conn then conn:Disconnect() end
				watchFolder(c)
			end
		end)
		table.insert(self.conns, conn :: RBXScriptConnection)
	end
end

local function placeLabel(station: string): string
	local corner = tostring(((Config :: any).PASSES or {}).CORNER_DESK or "")
	if corner ~= "" and station == corner then return "CORNER OFFICE" end
	if station == "QA_TesterDesk" then return "QUALITY ASSURANCE" end -- TESTER (2026-10-18): the QA corner's green (TesterCorner.STATION)
	local n = station:match("^TraderStation_(%d+)")
	return if n then ("DESK %s"):format(n) else "THE DESK"
end

function Putt:_ownerKey(m: Instance): string
	return tostring(m:GetAttribute("BSOwner") or m:GetAttribute("BSStation") or "?")
end

--[[
	(2026-10-16): the felt's height along the line, measured once (first
	Studio run: the mesh green has a ramp from 0.11 up to a 0.23 plateau round
	the cup, and the flat roll went through it). Rays straight down onto the
	felt parts only (their CanQuery is off, so it is lifted for the rays),
	every STEP from just behind the ball spot to past the far end. The cup's
	own hole is filled across; the far end is where the felt stops or steps
	down. Returns (surf for Defs.puttSurfY, or nil; the edge past the cup, or nil).
]]
local SURF_STEP = 0.05
function Putt:_measureFelt(m: Instance, ball: BasePart, cupAt: Vector3, fwd: Vector3, dist: number, boxEdge: number, cupR: number): (any?, number?)
	local parts: { BasePart } = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d ~= ball then
			for _, suf in ipairs({ "Turf", "TurfLight", "Felt", "Base" }) do
				if d.Name == suf or d.Name:sub(-(#suf + 1)) == "_" .. suf then
					table.insert(parts, d)
					break
				end
			end
		end
	end
	if #parts == 0 then return nil, nil end
	local was: { [BasePart]: boolean } = {}
	for _, p in ipairs(parts) do
		was[p] = p.CanQuery
		p.CanQuery = true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = parts
	local from = dist + 0.25
	local n = math.floor((from + boxEdge + 0.1) / SURF_STEP) + 1
	local raw: { number? } = {}
	for i = 1, n do
		local u = from - (i - 1) * SURF_STEP
		local p = cupAt - fwd * u
		local hit = Workspace:Raycast(Vector3.new(p.X, cupAt.Y + 3, p.Z), Vector3.new(0, -6, 0), params)
		raw[i] = if hit then hit.Position.Y else nil
	end
	for p, q in pairs(was) do p.CanQuery = q end
	-- the far end: past the cup, the first miss or step down
	local last = n
	local prevY: number? = nil
	for i = 1, n do
		local u = from - (i - 1) * SURF_STEP
		if math.abs(u) <= cupR + 0.03 then continue end -- the hole
		local y = raw[i]
		if u < 0 and (y == nil or (prevY and y < (prevY :: number) - 0.06)) then
			last = i - 1
			break
		end
		if y then prevY = y end
	end
	-- the hole and any gap: filled across from the nearest heights either side
	local ys: { number } = {}
	for i = 1, last do
		local u = from - (i - 1) * SURF_STEP
		ys[i] = if math.abs(u) <= cupR + 0.03 then (nil :: any) else raw[i]
	end
	local any = false
	for i = 1, last do
		if ys[i] == nil then
			local a, b = nil, nil
			for j = i - 1, 1, -1 do if ys[j] ~= nil then a = j break end end
			for j = i + 1, last do
				local uj = from - (j - 1) * SURF_STEP
				if raw[j] ~= nil and math.abs(uj) > cupR + 0.03 then b = j break end
			end
			local ya, yb = a and ys[a], b and raw[b]
			ys[i] = if ya and yb then ya + (yb - ya) * (i - a) / (b - a) else (ya or yb or (nil :: any))
		end
		if ys[i] ~= nil then any = true end
	end
	if not any or last < 2 then return nil, nil end
	for i = 1, last do
		if ys[i] == nil then ys[i] = cupAt.Y - 0.065 end
	end
	local edge = math.max(-(from - (last - 1) * SURF_STEP), cupR)
	return { from = from, step = SURF_STEP, ys = ys }, edge
end

function Putt:_adopt(m: Instance)
	if not m:IsA("Model") or m.Parent == nil then return end
	if m:GetAttribute("BSWardrobe") ~= GREEN_ID then return end
	for _, rec in pairs(self.greens) do
		if rec.model == m then return end
	end
	local ball = named(m, { "Ball" })
	local cup = named(m, { "Hole", "Cup" })
	local felt = named(m, { "Turf", "Felt" }) or named(m, { "Base" })
	if not (ball and cup and felt) then
		warn(("[Putt] %s has no Ball / Hole / Turf; it stays a cosmetic"):format(m:GetFullName()))
		return
	end
	local b = ball :: BasePart
	-- the ball comes off the prop's weld so a tee can move it
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("WeldConstraint") and (d.Part0 == b or d.Part1 == b) then d:Destroy() end
		if (d:IsA("Weld") or d:IsA("Motor6D")) and ((d :: any).Part0 == b or (d :: any).Part1 == b) then d:Destroy() end
	end
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false

	local orig = b.Position
	local he = halfExtents(b)
	local ballR = math.min(he.X, he.Y, he.Z)
	-- (2026-10-16): the cup's radius from its own flat size, not its world box
	-- (the desk turns the green, and a turned disc's box read 0.141 for 0.11)
	local cp = cup :: BasePart
	local flatSizes = {}
	for _, ax in ipairs({ { cp.CFrame.XVector, cp.Size.X }, { cp.CFrame.YVector, cp.Size.Y }, { cp.CFrame.ZVector, cp.Size.Z } }) do
		if math.abs(ax[1].Y) < 0.7 then table.insert(flatSizes, ax[2]) end
	end
	local ce = halfExtents(cp)
	local cupFlat = if #flatSizes >= 2 then math.min(flatSizes[1], flatSizes[2]) / 2 else math.min(ce.X, ce.Z)
	local cupR = math.clamp(cupFlat, ballR * 1.25, 0.4)
	local cupAt = Vector3.new(cp.Position.X, orig.Y, cp.Position.Z)
	local line = Vector3.new(cupAt.X - orig.X, 0, cupAt.Z - orig.Z)
	if line.Magnitude < 0.3 then
		warn(("[Putt] %s: the ball sits on the cup; it stays a cosmetic"):format(m:GetFullName()))
		return
	end
	local fwd = line.Unit
	local side = fwd:Cross(Vector3.yAxis).Unit
	-- the felt, in the line's frame: how far on past the cup, how wide about the line
	local edge = 0
	for _, c in ipairs(corners(felt :: BasePart)) do
		edge = math.max(edge, (c - cupAt):Dot(fwd))
	end
	-- (2026-10-16): the half-width is the felt's own side, measured square to
	-- the line in the felt's frame along the whole roll (the corners overstated
	-- it on a line that is not parallel to the felt: 0.72 for about 0.6)
	local fp = felt :: BasePart
	local function exitAlong(at: Vector3, dir: Vector3): number
		local lp = fp.CFrame:PointToObjectSpace(at)
		local ld = fp.CFrame:VectorToObjectSpace(dir)
		local hs = fp.Size / 2
		if math.abs(lp.X) > hs.X or math.abs(lp.Z) > hs.Z then return math.huge end -- off this felt's box
		-- through the felt's long side only (the axis most across the line), not its ends
		local k = if math.abs(ld.X) >= math.abs(ld.Z) then "X" else "Z"
		local dv, pv, hv = (ld :: any)[k], (lp :: any)[k], (hs :: any)[k]
		if math.abs(dv) < 1e-6 then return math.huge end
		return math.max(((if dv > 0 then hv else -hv) - pv) / dv, 0)
	end
	local surf, surfEdge = self:_measureFelt(m, b, cupAt, fwd, line.Magnitude, edge, cupR)
	if surfEdge then edge = surfEdge end
	local halfW = math.huge
	for i = 0, 10 do
		local at = orig + fwd * ((line.Magnitude + edge) * i / 10)
		halfW = math.min(halfW, exitAlong(at, side), exitAlong(at, -side))
	end
	if halfW == math.huge then halfW = 0.6 end
	halfW = math.max(halfW, ballR * 2)
	-- the floor past the end (where a LONG drops)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex: { Instance } = { m }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then table.insert(ex, plr.Character) end
	end
	params.FilterDescendantsInstances = ex
	params.RespectCanCollide = true
	local past = cupAt + fwd * (edge + 0.35) + Vector3.new(0, 0.5, 0)
	local hit = Workspace:Raycast(past, Vector3.new(0, -6, 0), params)
	local floorY = if hit and hit.Position.Y < orig.Y then hit.Position.Y else orig.Y - ballR - 0.06

	local station = tostring(m:GetAttribute("BSStation") or "")
	local slot = self.stationSlot[station]
	if not slot then
		self.nextSlot += 1
		slot = self.nextSlot
		self.stationSlot[station] = slot
	end
	local old = self.greens[slot]
	if old then self:_kill(old) end

	local rec = {
		slot = slot,
		model = m,
		ball = b,
		ballAlpha = b.Transparency,
		ballTurn = b.CFrame - b.Position,
		orig = orig,
		cup = cupAt,
		ballR = ballR,
		cupR = cupR,
		edge = edge,
		halfW = halfW,
		floorY = floorY,
		surf = surf, -- (2026-10-16): the felt's height along the line (Defs.puttSurfY)
		fwd = fwd,
		station = station,
		place = placeLabel(station),
		owner = self:_ownerKey(m),
		addr = nil :: any,
		rolling = nil :: number?,
		dead = false,
	}
	self.greens[slot] = rec
	self:_toTee(rec)
	m:SetAttribute(ATTR_PLACE, rec.place)
	m:SetAttribute(ATTR_STREAK, self.streaks[rec.owner] or 0)
	m:SetAttribute(Defs.ATTR_KIND, ID.PUTT)
	m:SetAttribute(Defs.ATTR_SLOT, slot)
	m:SetAttribute(Defs.ATTR_PROMPT_PART, (felt :: BasePart).Name)
	CollectionService:AddTag(m, Defs.TAG)
	if RunService:IsStudio() then
		print(("[Putt] green at %s (slot %d): tee->cup %.2f studs, cup r %.3f, ball r %.3f, past the cup %.2f, half-width %.2f, drop %.2f")
			:format(station, slot, line.Magnitude, cupR, ballR, edge, halfW, orig.Y - ballR - floorY))
		if surf then
			local lo, hi = math.huge, -math.huge
			for _, y in ipairs(surf.ys) do lo, hi = math.min(lo, y), math.max(hi, y) end
			print(("[Putt]   felt height %.3f..%.3f over %d samples (ball spot %.3f, at the cup %.3f)"):format(
				lo, hi, #surf.ys, surf.ys[1], (Defs.puttSurfY(surf, cupAt, fwd, cupAt, 0) or 0)))
		else
			print("[Putt]   felt height: not measured (flat)")
		end
	end
end

function Putt:_kill(rec: any)
	rec.dead = true
	rec.rolling = nil
	if rec.addr then self.addr[rec.addr.who] = nil end
	rec.addr = nil
	if self.greens[rec.slot] == rec then self.greens[rec.slot] = nil end
end

function Putt:_drop(m: Instance)
	for _, rec in pairs(self.greens) do
		if rec.model == m then
			self:_kill(rec)
			return
		end
	end
end

function Putt:_alive(rec: any): boolean
	return rec ~= nil and not rec.dead and rec.model.Parent ~= nil and rec.ball.Parent ~= nil
end

function Putt:_teeIndex(rec: any): number
	return Defs.puttTeeFor(self.streaks[rec.owner] or 0)
end

function Putt:_teeAt(rec: any): Vector3
	local p = Defs.puttTee(rec.orig, rec.cup, self:_teeIndex(rec))
	-- (2026-10-16): on the felt's own height (tee 1 is on the ramp)
	local sy = Defs.puttSurfY(rec.surf, rec.cup, rec.fwd, p, rec.ballR)
	return if sy then Vector3.new(p.X, sy, p.Z) else p
end

-- the green's ball back on the tee the desk's streak calls for, and seen
function Putt:_toTee(rec: any)
	if not self:_alive(rec) then return end
	rec.ball.CFrame = CFrame.new(self:_teeAt(rec)) * rec.ballTurn
	rec.ball.Transparency = rec.ballAlpha
end

function Putt:_setStreak(rec: any, n: number)
	self.streaks[rec.owner] = n
	-- every green of this owner (there is one; a replaced one is dead)
	for _, r in pairs(self.greens) do
		if r.owner == rec.owner and self:_alive(r) then r.model:SetAttribute(ATTR_STREAK, n) end
	end
end

-- ── requests (Interactables routes kind PUTT here, after its budget and phase gates) ──
function Putt:request(plr: Player, slot: number, act: string, held: any)
	if P().ENABLED == false then return end
	local name = plr.Name
	if act == "use" then
		self:_address(plr, slot)
	elseif act == "charge" then
		local rec = self.addr[name]
		if not (self:_alive(rec) and rec.addr and rec.addr.who == name and not rec.rolling) then return end
		self.chargeAt[name] = os.clock()
		rec.addr.at = os.clock()
	elseif act == "cancel" then
		self.chargeAt[name] = nil
	elseif act == "leave" then
		self.chargeAt[name] = nil
		local rec = self.addr[name]
		self.addr[name] = nil
		if rec and rec.addr and rec.addr.who == name then rec.addr = nil end
	elseif act == "putt" then
		self:_putt(plr, held)
	end
end

function Putt:_nope(plr: Player, why: string)
	self.it.effect:FireClient(plr, { fx = FX.PUTT_NOPE, why = why })
end

function Putt:_address(plr: Player, slot: number)
	local rec = self.greens[slot]
	if not self:_alive(rec) then return end
	if not self.it:_near(plr, rec.model, ID.PUTT) then return end
	if not self.it:_cooled(plr, ID.PUTT) then return end
	local now = os.clock()
	if rec.rolling then return self:_nope(plr, "rolling") end
	local a = rec.addr
	if a and a.who ~= plr.Name and now - a.at < (P().ADDRESS_TIME or 12) then
		return self:_nope(plr, "busy")
	end
	-- over one ball at a time
	local prev = self.addr[plr.Name]
	if prev and prev ~= rec and prev.addr and prev.addr.who == plr.Name then prev.addr = nil end
	rec.addr = { who = plr.Name, at = now }
	self.addr[plr.Name] = rec
	self.chargeAt[plr.Name] = nil
	-- (2026-10-21): pressed PUTT from a chair (a touch had seated her): stand up
	-- first; the seat guard keeps her out of it while she putts
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart and SG().ON ~= false then
		task.spawn(function()
			local okS, SeatSafe = pcall(function() return require(script.Parent:WaitForChild("SeatSafe")) :: any end)
			if okS and SeatSafe then pcall(SeatSafe.standUp, hum) end
		end)
	end
	pcall(self._guardTick, self)
	local tee = self:_teeAt(rec)
	local dist = Vector3.new(rec.cup.X - tee.X, 0, rec.cup.Z - tee.Z).Magnitude
	self.it.effect:FireClient(plr, {
		fx = FX.PUTT_READY,
		slot = rec.slot,
		model = rec.model,
		tee = tee,
		cup = rec.cup,
		dist = dist,
		ft = Defs.puttFeet(dist),
		place = rec.place,
		time = P().ADDRESS_TIME or 12,
	})
end

function Putt:_putt(plr: Player, held: any)
	local name = plr.Name
	local now = os.clock()
	local t0 = self.chargeAt[name]
	self.chargeAt[name] = nil
	if not t0 then return end
	local rec = self.addr[name]
	if not (self:_alive(rec) and rec.addr and rec.addr.who == name) or rec.rolling then return end
	if now - (self.lastPutt[name] or -math.huge) < (P().COOLDOWN or 1) then return end
	if not self.it:_near(plr, rec.model, ID.PUTT) then return end

	-- THE HOLD: the server's own clock between the two remotes is the truth;
	-- the client's `held` only within HOLD_SLACK of it
	local served = now - t0
	local claimed = tonumber(held)
	local h = Defs.puttHold(claimed, served)
	local _, _, tap = Defs.puttMeter()
	if h < tap then return end -- a tap is no putt (still over the ball)

	self.lastPutt[name] = now
	self.addr[name] = nil
	rec.addr = nil
	local tee = self:_teeAt(rec)
	local dist = Vector3.new(rec.cup.X - tee.X, 0, rec.cup.Z - tee.Z).Magnitude
	local outcome, grade = Defs.puttOutcome(h, dist, self.rng:NextNumber())
	local seed = self.rng:NextInteger(1, 1073741823)
	local opts = { ballR = rec.ballR, cupR = rec.cupR, edge = rec.edge, halfW = rec.halfW, floorY = rec.floorY, surf = rec.surf }
	local path = Defs.puttPath(tee, rec.cup, outcome, seed, opts)
	local windup = P().WINDUP or 0.15
	local back = windup + math.max(path.total + (P().RETURN_PAUSE or 0.5), P().RETURN_MIN or 2)
	self.token += 1
	local token = self.token
	rec.rolling = token
	rec.ball.Transparency = 1 -- a local copy rolls on every client
	self.it:_fire(FX.PUTT_ROLL, {
		who = name,                   -- Player.Name: identity; clients render DisplayName
		slot = rec.slot,
		model = rec.model,
		ball = rec.ball,
		tee = tee,
		cup = rec.cup,
		outcome = outcome,
		grade = grade,
		seed = seed,
		ballR = rec.ballR,
		cupR = rec.cupR,
		edge = rec.edge,
		halfW = rec.halfW,
		floorY = rec.floorY,
		surf = rec.surf,
		windup = windup,
		back = back,
		dist = dist,
		ft = Defs.puttFeet(dist),
		place = rec.place,
		held = h,
	})
	if RunService:IsStudio() then
		print(("[Putt] %s held %.3f (client %s, server %.3f) err %+.3f half %.3f dist %.2f -> %s %s"):format(
			name, h, tostring(claimed), served, h - Defs.puttGreenAt(), Defs.puttGreenHalf(dist), dist, grade, outcome))
	end

	if outcome == "IN" then
		task.delay(windup + (path.through or path.roll), function()
			if rec.rolling ~= token or not self:_alive(rec) then return end
			self:_score(rec, name, dist)
		end)
	else
		task.delay(windup + path.roll, function()
			if rec.rolling ~= token or not self:_alive(rec) then return end
			self:_setStreak(rec, 0)
		end)
	end
	task.delay(back, function()
		if rec.rolling ~= token then return end
		rec.rolling = nil
		self:_toTee(rec)
	end)
end

-- a make: once per putt (the caller's token check), when the ball is over the cup
function Putt:_score(rec: any, who: string, dist: number)
	local n = (self.streaks[rec.owner] or 0) + 1
	self:_setStreak(rec, n)
	local luck, noLuck, luckLeft = self:_luck(who, rec)
	self.it:_fire(FX.PUTT_SCORE, {
		who = who,
		slot = rec.slot,
		model = rec.model,
		at = rec.cup,
		streak = n,
		ft = Defs.puttFeet(dist),
		place = rec.place,
		luck = luck,
		noLuck = noLuck,
		luckLeft = luckLeft,
	})
end

--[[
	The luck nudge (PUTT.LUCK): SECONDS (a quarter of a short hoop make),
	times DECAY for every lucky putt this player had inside WINDOW, nothing
	under MIN_GRANT. Only while TRADING, only with the hoop's handler wired
	(Main: Fortune:addLuck), only for a player still here, and only with
	ENABLED. Returns (seconds, why-not, luck left).
]]
function Putt:_luck(who: string, rec: any?): (number, string?, number?)
	local L = P().LUCK or {}
	if L.ENABLED ~= true then return 0, "off", nil end
	-- TESTER (2026-10-18): a loaned green (the dev panel's, or the QA corner's) pays no luck
	if rec and rec.model and rec.model:GetAttribute("BSLoan") == true then return 0, "loan", nil end
	if not Players:FindFirstChild(who) then return 0, "gone", nil end
	if not self.it:_tradingLive() then return 0, "offclock", nil end
	local handler = self.it._luckHandler
	if not handler then return 0, "unwired", nil end
	local now = os.clock()
	local log = self.luckLog[who] or {}
	for k = #log, 1, -1 do
		if now - log[k] > (L.WINDOW or 90) then table.remove(log, k) end
	end
	self.luckLog[who] = log
	local seconds = math.floor((L.SECONDS or 5) * (L.DECAY or 0.5) ^ #log + 0.5)
	if seconds < (L.MIN_GRANT or 2) then return 0, "cooldown", nil end
	local ok, left = pcall(handler, seconds)
	if not ok then
		warn("[Putt] luck handler: " .. tostring(left))
		return 0, "unwired", nil
	end
	table.insert(log, now)
	return seconds, nil, tonumber(left)
end

-- ── the day and the players ──
function Putt:onPhase(phase: string)
	if phase ~= Config.PHASE.PREP then return end
	-- a new day: every desk's streak starts again (the per-day count)
	table.clear(self.streaks)
	for _, rec in pairs(self.greens) do
		if self:_alive(rec) then
			rec.model:SetAttribute(ATTR_STREAK, 0)
			if not rec.rolling then self:_toTee(rec) end
		end
	end
end

function Putt:onPlayerRemoving(plr: Player)
	local name = plr.Name
	self.chargeAt[name] = nil
	self.lastPutt[name] = nil
	local rec = self.addr[name]
	self.addr[name] = nil
	if rec and rec.addr and rec.addr.who == name then rec.addr = nil end
	-- (the luck log stays, keyed on the name: rejoining does not reset the decay)
end

-- probes and tests: the green records, by slot
function Putt:list(): { any }
	local out = {}
	for _, rec in pairs(self.greens) do
		if self:_alive(rec) then table.insert(out, rec) end
	end
	table.sort(out, function(a, b) return a.slot < b.slot end)
	return out
end

function Putt:destroy()
	for _, c in ipairs(self.conns) do c:Disconnect() end
	table.clear(self.conns)
end

return Putt
