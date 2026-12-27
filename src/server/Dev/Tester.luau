--!nonstrict
--[[
	Tester — TESTER (2026-10-18; docs/TESTER_2026-10-18.md). The owner: "add
	a testing area for the golf stuff. I cannot see it as I do not own it."

	The dev panel's TESTER tab, its PLAYTEST rows "12 · GOLF & TOYS", and the
	QUALITY ASSURANCE corner (shared/TesterCorner). Usable in Studio AND in a
	live server, by an authorised developer only.

	── WHO, CHECKED TWICE ON EVERY ACTION ─────────────────────────────
	  1. DevPanel:_handle runs `_authorised(plr)` before it looks at the
	     packet (Studio, or Config.DEV.USER_IDS / the group rank, and
	     Config.DEV.LIVE). A player who is not on the list gets "Not
	     authorised." and no UI at all (DevPanel's own header).
	  2. Every action here starts with `self:_guard(plr)`, which asks
	     DevPanel:_authorised again, so no other path into these functions
	     (a future caller, a test) can skip it.

	── WHY THESE RUN IN A PUBLIC LIVE SERVER (liveSafe) ──────────────
	DevGate keeps everything that touches the run, the Bank or other people
	to Studio / a private developer server. These rows are `mutates = false,
	liveSafe = true` because each one only touches the developer herself:
	  * a LOAN is a cosmetic on her own body or desk, kept in
	    Wardrobe.devLent (memory). It is never written to the profile, Save
	    or a DataStore, never counts as owned (Save:ownsCosmetic,
	    equippedOf, loadouts and the shop read the profile), and is cleared
	    when she leaves. A loaned green carries BSLoan: Putt pays no luck.
	  * moving her (a desk, the course, the hoop, the corner) moves only her.
	  * a DEV golf round (START AT HOLE n, SKIP, RESET) never reaches the
	    board and pays no luck (Golf.dev).
	  * GIVE ME A BASKETBALL is what TAKE A BALL gives anyone at the hoop.
	Two kinds stay behind the gate: a TOOL loan (a paid tool in a real run
	when ownership is enforced) needs Studio or a private developer server,
	and a STUNT row only aliases the STUNTS tab's Studio-only fire.

	── WIRING (Main, guarded, after the dev panel and Interactables) ──
	    local tester = require(Server.Dev.Tester).new({ svc = svc, devPanel = devPanel })
	    tester:registerDevActions(devPanel)
	    tester:buildCorner()   -- Studio only; a live corner is the client's
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GolfCourse = require(Shared:WaitForChild("GolfCourse"))
local TesterCorner = require(Shared:WaitForChild("TesterCorner"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Services = script.Parent.Parent:WaitForChild("Services")
local SeatSafe = require(Services:WaitForChild("SeatSafe"))
local Wardrobe = require(Services:WaitForChild("Wardrobe"))

local IS_STUDIO = RunService:IsStudio()
local GREEN = "PUTTING_GREEN"
local PUTTER = "GOLF_PUTTER"
local BALL_TOOL = "BBH_Basketball"
local GOLF_SECTION = "GOLF & TOYS"

local function TC(): any
	return (Config :: any).TESTER or {}
end

local Tester = {}
Tester.__index = Tester

-- the try-on sections, in this order (anything else after them, alphabetically)
Tester.KIND_ORDER = { "outfit", "accessory", "flair", "wrist", "neck", "waist", "desk", "shelf", "floor", "tool", "stunt" }
local KIND_TITLE = {
	outfit = "SUITS", accessory = "ACCESSORIES", flair = "FLAIR (NAMEPLATES)", wrist = "WRIST", neck = "NECK",
	waist = "WAIST", desk = "ON THE DESK", shelf = "THE SHELF", floor = "THE FLOOR", tool = "IN YOUR HAND",
	stunt = "STUNTS (SCENES)",
}

-- every cosmetic the game knows, once each: the Cash list, the Robux suits,
-- the group lanyard (the same three lists Wardrobe and ItemArt read)
function Tester.items(): { any }
	local out, seen = {}, {}
	local function add(item: any, tier: string)
		local id = typeof(item) == "table" and item.id
		if typeof(id) == "string" and not seen[id] then
			seen[id] = true
			table.insert(out, { id = id, name = tostring(item.name or id), kind = tostring(item.kind or "?"),
				cost = tonumber(item.cost), tier = tier, pass = item.pass })
		end
	end
	for _, it in ipairs(Config.COSMETICS or {}) do add(it, "cash") end
	for _, it in ipairs((Config :: any).PASS_COSMETICS or {}) do add(it, "robux") end
	local g = (Config :: any).GROUP_REWARD and (Config :: any).GROUP_REWARD.ITEM
	if g then add(g, "group") end
	return out
end

-- is (u, v) on any hole's felt (inside its polygon)?
-- GOLF v2 (2026-10-21): (u, v) is in the old course frame (COURSE_SPOTS are
-- written in it); the holes are spread out, so it is checked in the world
function Tester.onFelt(u: number, v: number): boolean
	local w = GolfCourse.legacyWorld(u, v, 0)
	return GolfCourse.feltAtXZ(w.X, w.Z) ~= nil
end

-- is (u, v) inside any hole's footprint box? (GOLF v2: one box per hole)
function Tester.inFootprint(u: number, v: number): boolean
	local w = GolfCourse.legacyWorld(u, v, 0)
	return GolfCourse.holeAtXZ(w.X, w.Z, 0) ~= nil
end

function Tester.new(deps: any)
	local self = setmetatable({}, Tester)
	self.svc = (deps and deps.svc) or {}
	self.dp = deps and deps.devPanel
	self.toolLoans = {} :: { [number]: { [string]: boolean } }
	self.corner = nil :: Model?
	self.cornerWhy = nil :: string?
	self.event = Remotes.get("DevEvent")
	self.conns = {} :: { RBXScriptConnection }
	local function hook(plr: Player)
		-- a respawn empties the backpack: a loaned tool is gone with it.
		-- PRELIVE (2026-10-22): but not the BAG (Inventory keeps it across a
		-- respawn), so a loan that overflowed there outlived END LOAN. Each
		-- loan is now taken back (backpack and bag) before it is forgotten;
		-- deferred, so Inventory's own respawn handling has run first.
		table.insert(self.conns, plr.CharacterAdded:Connect(function()
			if self.toolLoans[plr.UserId] then
				task.defer(function()
					for id in pairs(table.clone(self.toolLoans[plr.UserId] or {})) do
						local ok, err = pcall(self._returnTool, self, plr, id)
						if not ok then warn("[Tester] respawn: loan " .. id .. " not taken back: " .. tostring(err)) end
					end
					self.toolLoans[plr.UserId] = nil
					self:_syncChip(plr)
				end)
			end
		end))
	end
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	table.insert(self.conns, Players.PlayerAdded:Connect(hook))
	table.insert(self.conns, Players.PlayerRemoving:Connect(function(plr)
		self.toolLoans[plr.UserId] = nil -- (Wardrobe forgets its own loans on leave)
	end))
	return self
end

-- ─────────────────────────────────────────────────────────────────────
-- the second check (see the header)
-- ─────────────────────────────────────────────────────────────────────
function Tester:_guard(plr: any): (boolean, string?)
	local dp = self.dp
	if not dp or not dp._authorised then return false, "No dev panel in this server." end
	local ok = dp:_authorised(plr)
	if not ok then return false, "Not authorised." end
	if TC().ENABLED == false then return false, "Config.TESTER.ENABLED is false." end
	return true, nil
end

function Tester:_send(plr: Player, payload: any)
	if plr.Parent ~= Players then return end
	pcall(function() self.event:FireClient(plr, payload) end)
end

-- the LOAN chip: Player attribute BSLoans = the lent ids (UI/Tester draws it
-- for the developer herself). nil when nothing is lent.
function Tester:_syncChip(plr: Player)
	if plr.Parent ~= Players then return end
	local ids = {}
	local w = self.svc.wardrobe
	if w and w.loansOf then
		for _, id in pairs(w:loansOf(plr)) do table.insert(ids, id) end
	end
	for id in pairs(self.toolLoans[plr.UserId] or {}) do table.insert(ids, id) end
	table.sort(ids)
	plr:SetAttribute("BSLoans", if #ids > 0 then table.concat(ids, ",") else nil)
end

-- ─────────────────────────────────────────────────────────────────────
-- loans
-- ─────────────────────────────────────────────────────────────────────
function Tester:lend(plr: Player, id: string): (boolean, string)
	local okG, why = self:_guard(plr)
	if not okG then return false, why :: string end
	local item = Wardrobe.findItem(id)
	if not item then return false, "No cosmetic " .. tostring(id) .. "." end
	local kind = tostring(item.kind or "")
	if kind == "tool" then return self:_lendTool(plr, id, item) end
	if kind == "stunt" then return false, "A stunt is a scene, not something you wear: use its row (STUNTS tab)." end
	local w = self.svc.wardrobe
	if not w then return false, "The wardrobe is not running in this server." end
	local ok, res = w:lend(plr, id)
	self:_syncChip(plr)
	if not ok then return false, tostring(res) end
	local where = if kind == "desk" or kind == "shelf" or kind == "floor"
		then " It goes on the desk you sit at (SIT AT MY DESK)."
		else ""
	return true, ("%s is on LOAN (%s). Not bought, not saved; END LOAN or leaving gives it back.%s"):format(
		string.upper(tostring(item.name)), kind, where)
end

function Tester:_lendTool(plr: Player, id: string, item: any): (boolean, string)
	-- a paid tool in a real run: Studio or a private developer server only
	local dp = self.dp
	local gateOk, gateWhy = true, ""
	if dp and dp._gate then gateOk, gateWhy = dp:_gate() end
	if not gateOk then
		return false, ("Tool loans run in Studio or a private developer server (%s)."):format(gateWhy)
	end
	local it = self.svc.interact
	local template = it and it.toolTemplates and it.toolTemplates[id]
	if not template then return false, ("%s has no tool template in this server."):format(id) end
	if it:_carries(plr, template.Name) then
		return true, ("You already carry %s (while ownership is not enforced every toy is everyone's)."):format(
			string.upper(tostring(item.name)))
	end
	local clone = template:Clone()
	clone:SetAttribute("BSLoan", true)
	pcall(function() it:_personalise(plr, clone) end)
	local ok, how = it:_giveTool(plr, clone, { overflow = "bag" })
	if not ok then return false, "No room for it: " .. tostring(how) end
	local t = self.toolLoans[plr.UserId] or {}
	t[id] = true
	self.toolLoans[plr.UserId] = t
	self:_syncChip(plr)
	return true, ("%s is on LOAN, in your hotbar or bag. A respawn or END LOAN takes it back."):format(
		string.upper(tostring(item.name)))
end

function Tester:_returnTool(plr: Player, id: string)
	local it = self.svc.interact
	local template = it and it.toolTemplates and it.toolTemplates[id]
	local name = if template then template.Name else id
	for _, where in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
		if where then
			for _, t in ipairs(where:GetChildren()) do
				if t:IsA("Tool") and t.Name == name and t:GetAttribute("BSLoan") == true then
					local inv = it and it.inventory
					if inv then pcall(inv.remove, plr, name) end
					if t.Parent then t:Destroy() end
				end
			end
		end
	end
	-- PRELIVE (2026-10-22): a loan that overflowed into the BAG has no Tool in
	-- the backpack or the hand; take it out of the bag too (only if the bagged
	-- copy IS the loan: an owned one is never touched)
	local inv = it and it.inventory
	if inv and inv.has then
		local key = if template and inv.keyOf then inv.keyOf(template) else name
		local okH, where, tool = pcall(inv.has, plr, key)
		if okH and where == "bag" and tool and tool:GetAttribute("BSLoan") == true then
			pcall(inv.remove, plr, key)
		end
	end
	local held = self.toolLoans[plr.UserId]
	if held then
		held[id] = nil
		if next(held) == nil then self.toolLoans[plr.UserId] = nil end
	end
end

-- TAKE OFF one item (`id`), or every loan (`id` nil). The look comes back
-- from the profile, exactly as it was (Wardrobe:apply).
function Tester:unlend(plr: Player, id: string?): (boolean, string)
	local okG, why = self:_guard(plr)
	if not okG then return false, why :: string end
	local w = self.svc.wardrobe
	if id == nil then
		local n = 0
		if w then
			for _ in pairs(w:loansOf(plr)) do n += 1 end
			w:unlend(plr, nil)
		end
		for tid in pairs(table.clone(self.toolLoans[plr.UserId] or {})) do
			n += 1
			self:_returnTool(plr, tid)
		end
		self:_syncChip(plr)
		return true, if n > 0 then ("%d loan(s) given back. You look exactly as before."):format(n) else "Nothing was on loan."
	end
	local item = Wardrobe.findItem(id)
	if not item then return false, "No cosmetic " .. tostring(id) .. "." end
	if item.kind == "tool" then
		if not (self.toolLoans[plr.UserId] or {})[id] then return true, "That tool is not on loan." end
		self:_returnTool(plr, id)
		self:_syncChip(plr)
		return true, string.upper(tostring(item.name)) .. " given back."
	end
	if not w then return false, "The wardrobe is not running in this server." end
	local ok = w:unlend(plr, id)
	self:_syncChip(plr)
	if not ok then return true, string.upper(tostring(item.name)) .. " was not on loan." end
	return true, string.upper(tostring(item.name)) .. " given back. That slot shows what you own again."
end

-- ─────────────────────────────────────────────────────────────────────
-- moving the developer
-- ─────────────────────────────────────────────────────────────────────
local function bodyOf(plr: Player): (Model?, BasePart?, Humanoid?)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and root and root:IsA("BasePart") and hum and hum.Health > 0) then return nil, nil, nil end
	return char, root :: BasePart, hum
end

local function charsExcept(): { Instance }
	local ex = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	return ex
end

-- the floor's top under `at` (collidable only), or nil. `at` is about floor
-- height: the ray starts 4 above it (the ceiling's underside is y 12)
local function floorUnder(at: Vector3, exclude: { Instance }?): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude or charsExcept()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(Vector3.new(at.X, at.Y + 4, at.Z), Vector3.new(0, -12, 0), params)
	return if hit then hit.Position else nil
end

-- nothing collidable where a body would stand at `floor`
local function standClear(floor: Vector3): (boolean, string?)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = charsExcept()
	local hits = Workspace:GetPartBoundsInBox(CFrame.new(floor + Vector3.new(0, 3.2, 0)), Vector3.new(2.2, 5.6, 2.2), params)
	for _, p in ipairs(hits) do
		if p.CanCollide then return false, p:GetFullName() end
	end
	return true, nil
end
Tester._standClear = standClear
Tester._floorUnder = floorUnder

-- stand `plr` on `floor`, facing `lookAt` (level). Out of any seat first.
function Tester:_moveTo(plr: Player, floor: Vector3, lookAt: Vector3): (boolean, string?)
	local char, root, hum = bodyOf(plr)
	if not (char and root and hum) then return false, "You have no character to move." end
	if root.Anchored or hum.PlatformStand then
		return false, "Your body is held by a beat (anchored or ragdolled). Wait for it to end."
	end
	if hum.SeatPart then SeatSafe.standUp(hum) end
	local lift = 3
	local okB, cf, size = pcall(function() return char:GetBoundingBox() end)
	if okB then
		local feet = (cf :: CFrame).Position.Y - (size :: Vector3).Y / 2
		lift = math.clamp(char:GetPivot().Position.Y - feet, 1, 12)
	end
	local p = floor + Vector3.new(0, lift + 0.1, 0)
	local look = Vector3.new(lookAt.X, p.Y, lookAt.Z)
	local target = if (look - p).Magnitude > 0.01 then CFrame.lookAt(p, look) else CFrame.new(p)
	if Workspace.StreamingEnabled then
		pcall(function() plr:RequestStreamAroundAsync(target.Position, 5) end)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	char:PivotTo(target)
	return true, nil
end

-- THE BACK NINE: beside THE PRO SHOP, off the felt (Config.TESTER.COURSE_SPOTS)
function Tester:courseSpot(): (Vector3?, string?)
	local spots = TC().COURSE_SPOTS or { { 18.2, 18.1 } }
	local last = "no spot configured"
	for _, s in ipairs(spots) do
		local u, v = tonumber(s[1]) or 0, tonumber(s[2]) or 0
		if Tester.onFelt(u, v) or Tester.inFootprint(u, v) then
			last = ("(%.1f, %.1f) is on the course"):format(u, v)
			continue
		end
		local want = GolfCourse.legacyWorld(u, v, 0) -- GOLF v2: the spots are in the old frame
		local floor = floorUnder(want)
		if not floor or math.abs(floor.Y - want.Y) > 0.5 then
			last = ("no floor at (%.1f, %.1f)"):format(want.X, want.Z)
			continue
		end
		local clear, what = standClear(floor)
		if clear then return floor, nil end
		last = "blocked by " .. tostring(what)
	end
	return nil, last
end

function Tester:toCourse(plr: Player): (boolean, string)
	local okG, why = self:_guard(plr)
	if not okG then return false, why :: string end
	local golf = self.svc.interact and self.svc.interact.golf
	if not (golf and golf.course) then return false, "The course is not built in this server (Golf failed or GOLF.ENABLED is false)." end
	local floor, whyNot = self:courseSpot()
	if not floor then return false, "No clear spot by the pro shop: " .. tostring(whyNot) end
	local rack = golf.rack
	local lookAt = if rack and rack.Parent then rack:GetPivot().Position else GolfCourse.at(1, 14.0, 16.4, nil, 0)
	local ok, err = self:_moveTo(plr, floor, lookAt)
	if not ok then return false, err :: string end
	return true, ("At THE PRO SHOP (%.1f, %.1f), on the floor. E there starts a real round; START A ROUND AT HOLE starts a DEV one."):format(floor.X, floor.Z)
end

-- beside your ball on its tee (after a DEV start / skip / reset): behind it,
-- against the hole's direction, 2 studs
function Tester:_toBall(plr: Player)
	local golf = self.svc.interact and self.svc.interact.golf
	local rec = golf and golf:_rec(plr.Name)
	if not (rec and rec.pos and rec.hole) then return end
	local h = GolfCourse.HOLES[rec.hole]
	local d = h.dir or { 0, 1 }
	-- GOLF v2 (2026-10-21): in the ball's own hole frame
	local at = GolfCourse.at(rec.hole, rec.pos[1] - d[1] * 2, rec.pos[2] - d[2] * 2, nil, 0.2)
	local floor = floorUnder(at) or at
	self:_moveTo(plr, floor, GolfCourse.at(rec.hole, rec.pos[1], rec.pos[2], nil, 0))
end

-- ─────────────────────────────────────────────────────────────────────
-- SIT AT MY DESK (then stand), THE GREEN, NOW
-- ─────────────────────────────────────────────────────────────────────
local function seatOf(station: Model): Seat?
	for _, d in ipairs(station:GetDescendants()) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then return d :: any end
	end
	return nil
end

-- the desk to use: the trader desk you sit at, else the nearest free one
function Tester:_desk(plr: Player, root: BasePart, hum: Humanoid): (Seat?, Model?)
	local w = self.svc.wardrobe
	local best, bestStation, bestD = nil, nil, math.huge
	for _, st in ipairs((w and w.stations) or {}) do
		if st.Parent and st.Name:match("^TraderStation_") then
			local seat = seatOf(st)
			if seat then
				if hum.SeatPart == seat then return seat, st end
				if seat.Occupant == nil and not seat.Disabled then
					local d = (seat.Position - root.Position).Magnitude
					if d < bestD then best, bestStation, bestD = seat, st, d end
				end
			end
		end
	end
	return best, bestStation
end

-- the adopted green record at `station`, or nil
function Tester:_greenAt(stationName: string): any
	local putt = self.svc.interact and self.svc.interact.putt
	if not putt then return nil end
	for _, r in ipairs(putt:list()) do
		if r.station == stationName and r.model and r.model.Parent and not r.dead then return r end
	end
	return nil
end

function Tester:sitAndStand(plr: Player): (boolean, string, any?)
	local okG, why = self:_guard(plr)
	if not okG then return false, why :: string, nil end
	local char, root, hum = bodyOf(plr)
	if not (char and root and hum) then return false, "You have no character.", nil end
	if root.Anchored or hum.PlatformStand then return false, "Your body is held by a beat. Wait for it to end.", nil end
	local seat, station = self:_desk(plr, root, hum)
	if not (seat and station) then return false, "No free trader desk.", nil end
	if not SeatSafe.isSeated(hum, seat) then
		SeatSafe.clearStale(hum)
		if hum.SeatPart and hum.SeatPart ~= seat then SeatSafe.standUp(hum) end
		root.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
		seat:Sit(hum)
		local t0 = os.clock()
		while not SeatSafe.isSeated(hum, seat) do
			if os.clock() - t0 > (tonumber(TC().SEAT_WAIT) or 3) then
				return false, "Could not sit at " .. station.Name .. ": " .. SeatSafe.describe(hum, seat), nil
			end
			task.wait(0.05)
		end
	end
	-- the green, if she wears or borrows one: placed by the Wardrobe on the
	-- sit, adopted by Putt a frame later
	local w = self.svc.wardrobe
	local wearsGreen = w and w._equipped and (w:_equipped(plr).floor == GREEN)
	local rec = nil
	if wearsGreen then
		local t0 = os.clock()
		repeat
			rec = self:_greenAt(station.Name)
			if not rec then task.wait(0.1) end
		until rec or os.clock() - t0 > (tonumber(TC().GREEN_WAIT) or 4)
	end
	SeatSafe.standUp(hum)
	local t1 = os.clock()
	while hum.SeatPart ~= nil and os.clock() - t1 < 2 do task.wait(0.05) end
	if hum.SeatPart ~= nil then
		return false, "Sat at " .. station.Name .. " but could not stand up: " .. SeatSafe.describe(hum, seat), rec
	end
	local n = station.Name:match("^TraderStation_(%d+)") or "?"
	if not wearsGreen then
		return true, ("Sat at desk %s and stood up. You have no green on: LEND ME THE PUTTING GREEN first."):format(n), nil
	end
	if not rec then
		return false, ("Sat at desk %s, but no green was adopted there (Putt not loaded, or PUTT.ENABLED false?)."):format(n), nil
	end
	-- beside the green, to its side, facing it (as the Putt suite stands)
	local fwd = Vector3.new(rec.cup.X - rec.orig.X, 0, rec.cup.Z - rec.orig.Z).Unit
	local pivot = rec.model:GetPivot().Position
	local spot = pivot + fwd:Cross(Vector3.yAxis) * 2.5
	local floor = floorUnder(spot, { char, rec.model }) or Vector3.new(spot.X, pivot.Y, spot.Z)
	self:_moveTo(plr, floor, pivot)
	return true, ("Desk %s: the green is on the floor beside it and stays. You are standing next to it: E (PUTT)."):format(n), rec
end

-- ─────────────────────────────────────────────────────────────────────
-- the QUALITY ASSURANCE corner (Studio: built here; live: by UI/Tester)
-- ─────────────────────────────────────────────────────────────────────
-- (2026-10-21): the QA corner is built ONLY in Studio (pure; the suite checks it)
function Tester.qaAllowed(isStudio: boolean): boolean
	return isStudio == true
end

function Tester:buildCorner(): (boolean, string)
	local QA = TC().QA or {}
	if QA.ENABLED == false then
		self.cornerWhy = "Config.TESTER.QA.ENABLED is false"
		return false, self.cornerWhy
	end
	if not Tester.qaAllowed(IS_STUDIO) then
		-- (2026-10-21): STUDIO ONLY. The owner asked why it exists in live; it
		-- is never built in a live server, on the server or on any screen.
		self.cornerWhy = "a live server: the QA corner is Studio-only"
		return false, self.cornerWhy
	end
	local old = Workspace:FindFirstChild(TesterCorner.MODEL)
	local ex = charsExcept()
	if old then table.insert(ex, old) end
	local clear, why = TesterCorner.clear(ex)
	if not clear then
		self.cornerWhy = why
		warn("[Tester] QUALITY ASSURANCE not built: " .. tostring(why))
		return false, tostring(why)
	end
	local model = TesterCorner.build(Workspace)
	self.corner = model
	-- the real green: the Wardrobe's template, a loan nobody owns
	local w = self.svc.wardrobe
	local template = w and w.props and w.props[GREEN]
	local folder = w and w._propFolder and w:_propFolder()
	if template and folder then
		local old2 = folder:FindFirstChild("QA_Green")
		if old2 then old2:Destroy() end
		local g = template:Clone()
		g.Name = "QA_Green"
		g:SetAttribute("BSStation", TesterCorner.STATION)
		g:SetAttribute("BSDeskKind", "floor")
		g:SetAttribute("BSStays", true)
		g:SetAttribute("BSLoan", true) -- Putt: no luck from the QA green
		g:SetAttribute("BSQA", true)
		g:PivotTo(TesterCorner.greenAt())
		g.Parent = folder
		model:SetAttribute("BSQAGreen", true)
	else
		warn("[Tester] QUALITY ASSURANCE: no PUTTING_GREEN template; the desk stands without its green")
	end
	self.cornerWhy = nil
	print(("[Tester] QUALITY ASSURANCE built at (%.1f, %.1f)%s"):format(TesterCorner.centre().X, TesterCorner.centre().Z,
		if template then " with the green" else ""))
	return true, "built"
end

function Tester:toQA(plr: Player): (boolean, string)
	local okG, why = self:_guard(plr)
	if not okG then return false, why :: string end
	if not Tester.qaAllowed(IS_STUDIO) then return false, "QUALITY ASSURANCE is Studio-only (2026-10-21)." end
	local at, lookAt = TesterCorner.standAt()
	local floor = floorUnder(at) or at
	local ok, err = self:_moveTo(plr, floor, lookAt)
	if not ok then return false, err :: string end
	local note = if IS_STUDIO
		then (if self.corner then "The green takes putts (no luck: it is a loan)." else ("No corner here: " .. tostring(self.cornerWhy)))
		else "In a live server only your screen has the corner; its green's prompt runs THE GREEN, NOW."
	return true, "QUALITY ASSURANCE. " .. note
end

-- ─────────────────────────────────────────────────────────────────────
-- the dev panel
-- ─────────────────────────────────────────────────────────────────────
function Tester:registerDevActions(dp: any)
	if not dp or not dp._add then return end
	self.dp = self.dp or dp
	local tester = self
	local function add(def)
		def.group = "TESTER"
		def.service = "tester"
		if def.mutates == nil then def.mutates = false end
		if def.liveSafe == nil then def.liveSafe = true end
		dp:_add(def)
	end
	local function golf(): any
		return tester.svc.interact and tester.svc.interact.golf
	end
	local function golfOr(plr: Player): (any, string?)
		local okG, why = tester:_guard(plr)
		if not okG then return nil, why end
		local g = golf()
		if not (g and g.course) then return nil, "The course is not built in this server." end
		return g, nil
	end

	-- ── GOLF & TOYS ──
	add({ id = "tester.greenNow", section = GOLF_SECTION, label = "THE GREEN, NOW",
		sub = "lend the green, sit at a free desk, stand beside it",
		run = function(_ctx, plr, _a)
			local ok, msg = tester:lend(plr, GREEN)
			if not ok then return false, msg end
			local ok2, msg2 = tester:sitAndStand(plr)
			return ok2, msg2
		end })
	add({ id = "tester.lendGreen", section = GOLF_SECTION, label = "LEND ME THE PUTTING GREEN",
		sub = "session only: never saved, never owned, gone when you leave",
		run = function(_ctx, plr, _a) return tester:lend(plr, GREEN) end })
	add({ id = "tester.endLoan", section = GOLF_SECTION, label = "END LOAN (EVERYTHING)",
		sub = "every loan back; you look exactly as before",
		run = function(_ctx, plr, _a) return tester:unlend(plr, nil) end })
	add({ id = "tester.sitDesk", section = GOLF_SECTION, label = "SIT AT MY DESK (THEN STAND)",
		sub = "your desk, or the nearest free one; the green stays when you stand",
		run = function(_ctx, plr, _a)
			local ok, msg = tester:sitAndStand(plr)
			return ok, msg
		end })
	add({ id = "tester.toCourse", section = GOLF_SECTION, label = "TELEPORT TO THE BACK NINE",
		sub = "beside THE PRO SHOP, on the floor",
		run = function(_ctx, plr, _a) return tester:toCourse(plr) end })
	add({ id = "tester.putter", section = GOLF_SECTION, label = "GIVE ME A PUTTER",
		sub = "THE EXECUTIVE PUTTER, in your hotbar",
		run = function(_ctx, plr, _a)
			local g, why = golfOr(plr)
			if not g then return false, why end
			if g.it:_carries(plr, PUTTER) then return true, "You already carry the putter." end
			if not g:_givePutter(plr, true) then return false, "No room for the putter (hotbar and bag full?)." end
			return true, "THE EXECUTIVE PUTTER is in your hand. A round still starts at the rack or with START A ROUND AT HOLE."
		end })
	add({ id = "tester.startHole", section = GOLF_SECTION, label = "START A ROUND AT HOLE",
		sub = "a DEV round: no board, no luck; you stand behind your ball",
		args = { { key = "hole", label = "HOLE", kind = "number", min = 1, max = 5, step = 1, default = 1 } },
		run = function(_ctx, plr, a)
			local g, why = golfOr(plr)
			if not g then return false, why end
			local ok, msg = g:devStart(plr, a.hole)
			if ok then tester:_toBall(plr) end
			return ok, msg
		end })
	add({ id = "tester.skipHole", section = GOLF_SECTION, label = "SKIP TO THE NEXT HOLE",
		sub = "the round becomes a DEV round",
		run = function(_ctx, plr, _a)
			local g, why = golfOr(plr)
			if not g then return false, why end
			local ok, msg = g:devSkip(plr)
			if ok and g:_rec(plr.Name) then tester:_toBall(plr) end
			return ok, msg
		end })
	add({ id = "tester.resetBall", section = GOLF_SECTION, label = "RESET MY BALL",
		sub = "back on this hole's tee, 0 strokes; a DEV round",
		run = function(_ctx, plr, _a)
			local g, why = golfOr(plr)
			if not g then return false, why end
			local ok, msg = g:devReset(plr)
			if ok then tester:_toBall(plr) end
			return ok, msg
		end })
	add({ id = "tester.ballCam", section = GOLF_SECTION, label = "TOGGLE BALL CAM",
		sub = "on your screen only (C on the course does the same)",
		run = function(_ctx, plr, _a)
			local okG, why = tester:_guard(plr)
			if not okG then return false, why end
			tester:_send(plr, { kind = "tester", op = "ballCam" })
			return true, "Ball cam toggled on your screen (the log line under this says which way)."
		end })
	add({ id = "tester.overlay", section = GOLF_SECTION, label = "OBSTACLE TIMING OVERLAY",
		sub = "the windmill, the lift doors and the chair, on your screen only",
		run = function(_ctx, plr, _a)
			local okG, why = tester:_guard(plr)
			if not okG then return false, why end
			tester:_send(plr, { kind = "tester", op = "overlay" })
			return true, "Overlay toggled on your screen."
		end })
	add({ id = "tester.toHoop", section = GOLF_SECTION, label = "TELEPORT TO THE HOOP",
		sub = "in front of the hoop, facing the rim",
		run = function(_ctx, plr, _a)
			local okG, why = tester:_guard(plr)
			if not okG then return false, why end
			local it = tester.svc.interact
			local hoop = it and it.hoops and it.hoops[1]
			if not (hoop and hoop.rim and hoop.rim.Parent) then return false, "No hoop in this server." end
			local rim = hoop.rim.Position
			local out = hoop.outward or Vector3.new(0, 0, -1)
			local want = rim + out * (tonumber(TC().HOOP_BACK) or 7)
			local floor = floorUnder(Vector3.new(want.X, rim.Y - 6, want.Z))
			if not floor then return false, "No floor in front of the hoop." end
			local ok, err = tester:_moveTo(plr, floor, rim)
			if not ok then return false, err end
			return true, "At the hoop. GIVE ME A BASKETBALL, or E on the ball by the post."
		end })
	add({ id = "tester.ball", section = GOLF_SECTION, label = "GIVE ME A BASKETBALL",
		sub = "what TAKE A BALL gives anyone",
		run = function(_ctx, plr, _a)
			local okG, why = tester:_guard(plr)
			if not okG then return false, why end
			local it = tester.svc.interact
			local hoop = it and it.hoops and it.hoops[1]
			if not hoop then return false, "No hoop in this server." end
			if it:_holding(plr, BALL_TOOL) or it:_carries(plr, BALL_TOOL) then return true, "You already have a ball." end
			if it.hoopAway and it.hoopAway[plr.Name] then return false, "Your ball is in the air; it is coming back." end
			local ok, how = it:_giveTool(plr, it:_hoopBallTool(hoop), { unique = true })
			if not ok then return false, "No room for the ball: " .. tostring(how) end
			return true, "A basketball, in your hotbar."
		end })
	-- (2026-10-21): the corner is Studio-only; in a live server the row refuses (toQA)
	add({ id = "tester.toQA", section = GOLF_SECTION, label = "TELEPORT TO QUALITY ASSURANCE",
		sub = "the testing corner north of the vending machine (Studio only)",
		run = function(_ctx, plr, _a) return tester:toQA(plr) end })
	-- PAPER TOSS (2026-10-22): the second intermission sport (Services/PaperToss)
	local function toss(): any
		return tester.svc.paperToss or (tester.svc.interact and tester.svc.interact.toss)
	end
	add({ id = "tester.tossOpen", section = GOLF_SECTION, label = "PAPER TOSS: OPEN IT NOW",
		sub = "the bins out in any phase, until the next phase change",
		run = function(_ctx, plr, _a)
			local okG, why = tester:_guard(plr)
			if not okG then return false, why end
			local s = toss()
			if not s then return false, "PaperToss is not running in this server." end
			return s:devOpen(true)
		end })
	add({ id = "tester.toBins", section = GOLF_SECTION, label = "PAPER TOSS: TELEPORT TO THE BINS",
		sub = "in front of THE MEMO DESK, facing the cabinet bin; TAKE A MEMO is there",
		run = function(_ctx, plr, _a)
			local okG, why = tester:_guard(plr)
			if not okG then return false, why end
			local s = toss()
			if not s then return false, "PaperToss is not running in this server." end
			if not s.set then return false, "The bins are away in this phase. PAPER TOSS: OPEN IT NOW first." end
			local spot, look = s:standSpot()
			local floor = floorUnder(spot + Vector3.new(0, 6, 0), { s.set }) or spot
			local ok, err = tester:_moveTo(plr, floor, look)
			if not ok then return false, err end
			return true, "At THE MEMO DESK. TAKE A MEMO (E), hold, let go in the green."
		end })
	add({ id = "tester.memo", section = GOLF_SECTION, label = "PAPER TOSS: GIVE ME A MEMO",
		sub = "what TAKE A MEMO gives anyone (the bins must be out)",
		run = function(_ctx, plr, _a)
			local okG, why = tester:_guard(plr)
			if not okG then return false, why end
			local s = toss()
			if not s then return false, "PaperToss is not running in this server." end
			return s:devGive(plr)
		end })
	add({ id = "tester.state", section = GOLF_SECTION, label = "TESTER STATE",
		run = function(_ctx, plr, _a)
			local okG, why = tester:_guard(plr)
			if not okG then return false, why end
			local w = tester.svc.wardrobe
			local loans = {}
			if w then for k, v in pairs(w:loansOf(plr)) do table.insert(loans, k .. "=" .. v) end end
			for id in pairs(tester.toolLoans[plr.UserId] or {}) do table.insert(loans, "tool=" .. id) end
			table.sort(loans)
			local g = golf()
			local rec = g and g:_rec(plr.Name)
			return true, ("loans: %s · golf: %s · QA corner: %s"):format(
				if #loans > 0 then table.concat(loans, ", ") else "none",
				if rec then ("hole %d, %d stroke(s)%s"):format(rec.hole, rec.strokes, if rec.dev then ", DEV" else "") else "no round",
				if IS_STUDIO then (if tester.corner then "built (server)" else ("not built: " .. tostring(tester.cornerWhy)))
					else "client-side (yours only)")
		end })

	-- ── TRY ANY COSMETIC: one row per item, grouped by kind, TAKE OFF beside it ──
	local items = Tester.items()
	local byKind: { [string]: { any } } = {}
	local kinds: { string } = {}
	for _, it in ipairs(items) do
		if not byKind[it.kind] then
			byKind[it.kind] = {}
			table.insert(kinds, it.kind)
		end
		table.insert(byKind[it.kind], it)
	end
	table.sort(kinds, function(a, b)
		local ia, ib = table.find(Tester.KIND_ORDER, a) or 99, table.find(Tester.KIND_ORDER, b) or 99
		if ia ~= ib then return ia < ib end
		return a < b
	end)
	-- a stunt row fires the STUNTS tab's own row for it (Studio-only, as there)
	local stuntRow: { [string]: string } = {}
	for _, a in ipairs(dp.actions or {}) do
		if a.group == "STUNTS" and typeof(a.sub) == "string" then stuntRow[a.sub] = a.id end
	end
	for _, kind in ipairs(kinds) do
		local section = "TRY ON · " .. (KIND_TITLE[kind] or string.upper(kind))
		for _, it in ipairs(byKind[kind]) do
			local id = it.id
			local price = if it.tier == "robux" then ("Robux · %s"):format(tostring(it.pass or "pass"))
				elseif it.tier == "group" then "group reward"
				elseif it.cost then ("$%s"):format(tostring(it.cost))
				else "free"
			if kind == "stunt" then
				local target = stuntRow[id]
				add({ id = "tester.try." .. id, section = section, label = string.upper(it.name),
					sub = ("%s · %s · fires the stunt on you (Studio)"):format(id, price),
					studioOnly = true, liveSafe = false,
					blocked = if target then nil else "NO STUNT ROW FOR THIS ONE",
					run = function(ctx, plr, _a)
						local okG, why = tester:_guard(plr)
						if not okG then return false, why end
						if not target then return false, "No STUNTS row fires " .. id .. "." end
						local res = ctx:_run(plr, target, nil)
						return res.ok == true, tostring(res.message)
					end })
				add({ id = "tester.off." .. id, section = section, label = "TAKE OFF", hidden = true,
					run = function(_ctx, plr, _a)
						local okG, why = tester:_guard(plr)
						if not okG then return false, why end
						return true, "A stunt ends on its own."
					end })
			else
				add({ id = "tester.try." .. id, section = section, label = string.upper(it.name),
					sub = ("%s · %s%s"):format(id, price, if kind == "tool" then " · Studio or a private dev server" else ""),
					alt = "tester.off." .. id, altLabel = "TAKE OFF",
					liveSafe = kind ~= "tool",
					run = function(_ctx, plr, _a) return tester:lend(plr, id) end })
				add({ id = "tester.off." .. id, section = section, label = "TAKE OFF " .. string.upper(it.name), hidden = true,
					run = function(_ctx, plr, _a) return tester:unlend(plr, id) end })
			end
		end
	end
	add({ id = "tester.offAll", section = "LOANS", label = "TAKE EVERY LOAN OFF", sub = "the same as END LOAN",
		run = function(_ctx, plr, _a) return tester:unlend(plr, nil) end })
end

function Tester:describe(): string
	local n = 0
	for _ in pairs(Tester.items()) do n += 1 end
	return ("Tester: %d cosmetics on the try-on list, QA corner %s"):format(n,
		if self.corner then "built"
			-- TESTER (2026-10-18): Main defers buildCorner, so at this print it has not run yet
			elseif IS_STUDIO then (if self.cornerWhy then ("not built (" .. tostring(self.cornerWhy) .. ")") else "building (deferred; [Tester] line follows)")
			else "client-side")
end

function Tester:destroy()
	for _, c in ipairs(self.conns) do c:Disconnect() end
	table.clear(self.conns)
end

return Tester
