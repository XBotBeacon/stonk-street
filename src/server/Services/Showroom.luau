--!strict
--[[
	Showroom (2026-10-21) — THE SHOWROOM. docs/GAMEPLAY_FIXES_2026-10-21.md §7.

	The owner: the corner room with the cigars, the humidor and the watch box
	"doesn't do anything". It is the bank room / boss's office
	(BrokeStreet_Map.Furnishings: WCH_WatchBox, CGR_CigarBox, CHM_IceBucket
	on the boss's desk). In the film the money is spent in rooms like this
	one: the watch, the cigar, the ice bucket. So the room is the firm's
	boutique: every display is a counter of things you can buy with the
	Cash your runs pay you (never the Bank).

	Each display has ONE prompt, LOOK CLOSER (G; THE SHOWROOM), which opens
	the client's card (client/Showroom.client.luau):

	  INSPECT   a close-up camera on the display and a name / price card,
	            one item at a time (Config.SHOWROOM.DISPLAYS[i].items)
	  TRY ON    a free, time-limited PREVIEW for everyone: the tester's
	            session-only loan path (Wardrobe:lend: memory only, never
	            saved or owned, BSLoan on every piece), taken back after
	            TRY_SECONDS, when you walk out, respawn or leave. The client
	            shows a TRYING ON chip with the time left. A tool (the
	            chocolate cigar, the cider) is HOLD ONE: the boss's station
	            lend (Stations: one a day, back at the bell).
	  BUY       Save:buyCosmetic (Cash only, the same path as the MENU shop's
	            card), then the look is applied (or the tool handed over).
	            The client asks twice (BUY, then CONFIRM $x).

	Everything is checked here again: the display is real, the item is on
	that display, the player is within reach of it.

	Remote: ReplicatedStorage.Remotes.ShowroomEvent (made here).
	  C->S { act = "try" | "untry" | "buy" | "close", display, id? }
	  S->one { kind = "open", display, title, items } · { kind = "say", text, tone }
	         · { kind = "try", id, name, untilT } · { kind = "untry" } · { kind = "owned", id }
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local Showroom = {}
Showroom.__index = Showroom

local function SR(): any
	return Config.SHOWROOM or {}
end

local function findItem(id: string): any
	for _, list in ipairs({ Config.COSMETICS or {}, Config.PASS_COSMETICS or {} }) do
		for _, it in ipairs(list) do
			if it.id == id then return it end
		end
	end
	return nil
end
Showroom.findItem = findItem

local WORN = { outfit = true, accessory = true, flair = true, wrist = true, neck = true, waist = true }
local DESK = { desk = true, shelf = true, floor = true }

-- pure: what TRY ON means for an item of `kind` ("wear" | "desk" | "hold" | nil)
function Showroom.tryMode(kind: string?): string?
	if kind and WORN[kind] then return "wear" end
	if kind and DESK[kind] then return "desk" end
	if kind == "tool" then return "hold" end
	return nil
end

local function biggest(m: Instance): BasePart?
	if m:IsA("BasePart") then return m end
	local best, vol = nil, -1
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > vol then best, vol = d, v end
		end
	end
	return best
end

function Showroom.new(deps: any)
	local self = setmetatable({}, Showroom)
	self.save = deps.save
	self.wardrobe = deps.wardrobe
	self.interact = deps.interact
	self.displays = {} :: { any }
	self.trying = {} :: { [number]: { id: string, token: number, display: number } }
	self.token = 0
	self.log = {} :: { any }
	self.remote = nil :: RemoteEvent?
	return self
end

function Showroom:_send(plr: Player, msg: any)
	local r = self.remote
	if r and plr.Parent == Players then pcall(function() r:FireClient(plr, msg) end) end
end

-- the displays on the map (by name, anywhere under BrokeStreet_Map)
function Showroom:_resolve()
	local map = Workspace:FindFirstChild("BrokeStreet_Map")
	for i, def in ipairs(SR().DISPLAYS or {}) do
		local m = map and map:FindFirstChild(tostring(def.model), true)
		if not m then
			warn(("[Showroom] %s is not on the map: no %s"):format(tostring(def.model), tostring(def.title)))
			continue
		end
		local host = biggest(m)
		if not host then continue end
		local items = {}
		for _, id in ipairs(def.items or {}) do
			if findItem(id) then table.insert(items, id) else warn("[Showroom] no cosmetic " .. tostring(id)) end
		end
		local rec = { index = i, def = def, model = m, host = host, items = items }
		table.insert(self.displays, rec)
		local p = Instance.new("ProximityPrompt")
		p.Name = "BS_ShowroomPrompt"
		p.ActionText = tostring(SR().ACTION or "LOOK CLOSER")
		p.ObjectText = tostring(def.title or "THE SHOWROOM")
		p.MaxActivationDistance = tonumber(SR().DIST) or 9
		p.HoldDuration = 0
		p.RequiresLineOfSight = false
		local ok, key = pcall(function() return (Enum.KeyCode :: any)[tostring(SR().KEY or "G")] end)
		p.KeyboardKeyCode = if ok and typeof(key) == "EnumItem" then key else Enum.KeyCode.G
		p.GamepadKeyCode = Enum.KeyCode.ButtonL1 -- off X (E) and Y (the station's F)
		-- stacked beside the station's TAKE A CIGAR / BOTTLE on the same part,
		-- and shown on touch whatever else is in reach (PromptStyle)
		-- (2026-10-22), verify pass: AlwaysShow let ONE G press fire the watch
		-- box AND the humidor (3 studs apart) and opened two cards. A keyboard is
		-- OnePerButton (the nearest G); touch keeps AlwaysShow (PromptStyle's
		-- BSTouchAlways), so the ring still stands beside TAKE A CIGAR there
		p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
		p:SetAttribute("BSTouchAlways", true)
		p:SetAttribute("BSStackOrder", 1)
		p.Parent = host
		rec.prompt = p
		p.Triggered:Connect(function(plr: Player) self:open(plr, i) end)
	end
	print(("[Showroom] %d display(s) on the floor"):format(#self.displays))
end

function Showroom:_near(plr: Player, rec: any, extra: number?): boolean
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not rec.host.Parent then return false end
	return (root.Position - rec.host.Position).Magnitude <= (tonumber(SR().DIST) or 9) + (extra or 7)
end

function Showroom:_view(plr: Player, id: string): any
	local item = findItem(id) or {}
	local owned = false
	if self.save and self.save.ownsCosmetic then
		local ok, res = pcall(self.save.ownsCosmetic, self.save, plr, id)
		owned = ok and res == true
	end
	return {
		id = id, name = tostring(item.name or id), cost = tonumber(item.cost) or 0, kind = tostring(item.kind or ""),
		desc = tostring(item.desc or ""), owned = owned, try = Showroom.tryMode(item.kind),
		robux = item.pass ~= nil,
	}
end

function Showroom:open(plr: Player, index: number)
	local rec = self.displays[index]
	if not rec or not self:_near(plr, rec, 2) then return end
	local items = {}
	for _, id in ipairs(rec.items) do table.insert(items, self:_view(plr, id)) end
	local cash = nil
	if self.save and self.save.view then
		local ok, v = pcall(self.save.view, self.save, plr)
		if ok and typeof(v) == "table" then cash = tonumber(v.cash) end
	end
	self:_send(plr, { kind = "open", display = index, title = tostring(rec.def.title or ""), items = items,
		cash = cash, at = rec.host, room = tostring(SR().ROOM or "THE SHOWROOM"), trySeconds = tonumber(SR().TRY_SECONDS) or 45 })
end

-- the item must be on that display, and the player at it
function Showroom:_check(plr: Player, index: any, id: any): (any, string?)
	local rec = self.displays[tonumber(index) or -1]
	if not rec then return nil, "That display is not here." end
	if typeof(id) ~= "string" or not table.find(rec.items, id) then return nil, "That is not in this case." end
	if not self:_near(plr, rec) then return nil, "Step up to the case." end
	return rec, nil
end

function Showroom:untry(plr: Player, silent: boolean?)
	local cur = self.trying[plr.UserId]
	if not cur then return end
	self.trying[plr.UserId] = nil
	if self.wardrobe and self.wardrobe.unlend then pcall(self.wardrobe.unlend, self.wardrobe, plr, cur.id) end
	plr:SetAttribute("BSTryOn", nil)
	if not silent then self:_send(plr, { kind = "untry" }) end
end

function Showroom:try(plr: Player, index: any, id: string): (boolean, string)
	local rec, why = self:_check(plr, index, id)
	if not rec then return false, why :: string end
	local item = findItem(id)
	local mode = Showroom.tryMode(item and item.kind)
	if mode == "hold" then
		-- the chocolate cigar / the cider: the boss's station lends one a day
		local it = self.interact
		if it and it.takeFromStation then
			local ok, what = it:takeFromStation(plr, id)
			if ok then return true, "In your hand. Take a bite." end
			if what == "already" then return false, "Today's has gone. One a day." end
			return false, "Nothing to hold right now (" .. tostring(what) .. ")."
		end
		return false, "Nothing to hold right now."
	end
	if not mode then return false, "That one cannot be tried on." end
	local w = self.wardrobe
	if not (w and w.lend) then return false, "The wardrobe is not running here." end
	self:untry(plr, true)
	local ok, res = w:lend(plr, id)
	if not ok then return false, "Could not try it on (" .. tostring(res) .. ")." end
	self.token += 1
	local token = self.token
	local secs = tonumber(SR().TRY_SECONDS) or 45
	self.trying[plr.UserId] = { id = id, token = token, display = rec.index }
	plr:SetAttribute("BSTryOn", id)
	self:_send(plr, { kind = "try", id = id, name = tostring(item.name or id), mode = mode,
		untilT = Workspace:GetServerTimeNow() + secs })
	table.insert(self.log, { who = plr.Name, id = id, at = os.clock() })
	task.delay(secs, function()
		local cur = self.trying[plr.UserId]
		if cur and cur.token == token then self:untry(plr) end
	end)
	return true, if mode == "desk" then "On your desk when you sit at one. Not bought, not saved."
		else "TRYING ON. Not bought, not saved."
end

function Showroom:buy(plr: Player, index: any, id: string): (boolean, string)
	local rec, why = self:_check(plr, index, id)
	if not rec then return false, why :: string end
	local item = findItem(id)
	if not item or item.pass ~= nil then return false, "That one is in the MENU shop." end
	if not (self.save and self.save.buyCosmetic) then return false, "The shop is shut in this server." end
	local ok, msg = self.save:buyCosmetic(plr, id)
	if not ok then return false, tostring(msg) end
	-- a bought look replaces the preview of it
	local cur = self.trying[plr.UserId]
	if cur and cur.id == id then self:untry(plr) end
	if self.wardrobe and self.wardrobe.apply then pcall(self.wardrobe.apply, self.wardrobe, plr) end
	if item.kind == "tool" and self.interact and self.interact.giveOwnedTool then
		pcall(self.interact.giveOwnedTool, self.interact, plr, id)
	end
	self:_send(plr, { kind = "owned", id = id })
	return true, tostring(msg)
end

function Showroom:_onRequest(plr: Player, req: any)
	if typeof(req) ~= "table" then return end
	local act = req.act
	local id = req.id
	if id ~= nil and (typeof(id) ~= "string" or #id > 40) then return end
	local ok, msg = false, ""
	if act == "try" then
		ok, msg = self:try(plr, req.display, id)
	elseif act == "untry" then
		self:untry(plr)
		return
	elseif act == "buy" then
		ok, msg = self:buy(plr, req.display, id)
	elseif act == "close" then
		return
	else
		return
	end
	self:_send(plr, { kind = "say", text = msg, tone = if ok then "good" else "warn" })
end

-- walking out of the room (WALK_AWAY from the display) ends a preview
function Showroom:_watch()
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then return end
		acc = 0
		for uid, cur in pairs(self.trying) do
			local plr = Players:GetPlayerByUserId(uid)
			local rec = self.displays[cur.display]
			if not plr then
				self.trying[uid] = nil
			elseif rec and not self:_near(plr, rec, tonumber(SR().WALK_AWAY) or 30) then
				self:untry(plr)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(plr) self.trying[plr.UserId] = nil end)
	local function hook(plr: Player)
		plr.CharacterRemoving:Connect(function() self:untry(plr) end)
	end
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	Players.PlayerAdded:Connect(hook)
end

function Showroom:start()
	if SR().ON == false then return end
	local folder = ReplicatedStorage:WaitForChild("Remotes", 10)
	if folder then
		local ev = folder:FindFirstChild("ShowroomEvent")
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = "ShowroomEvent"
			ev.Parent = folder
		end
		self.remote = ev :: RemoteEvent
		local okG, Guard = pcall(function() return require(script.Parent:FindFirstChild("RemoteGuard") :: any) :: any end)
		local handler = if okG and Guard and Guard.wrap then Guard.wrap("ShowroomEvent", function(p, r) self:_onRequest(p, r) end)
			else function(p: any, r: any) pcall(self._onRequest, self, p, r) end
		;(ev :: RemoteEvent).OnServerEvent:Connect(handler)
	end
	self:_resolve()
	self:_watch()
end

function Showroom:describe(): string
	return ("Showroom: %d display(s), try-on %ds"):format(#self.displays, tonumber(SR().TRY_SECONDS) or 45)
end

return Showroom
