--!nonstrict
--[[
	BathroomGags (2026-10-21) — the six bathroom fittings, measured on the
	real room: where each one landed (inside the bathroom, flat on a wall,
	clear of the existing fixtures), what each prompt does, and the copy.
	docs/WORLD_2026-10-21.md.

	  built         six fittings, every part inert, all inside the bathroom
	  clear         no fitting overlaps a BTH_ fixture (stalls, sink, mirror,
	                towels, toilets) or another fitting
	  walls         the door, the dryer, the terminal, the soap and the sign
	                face into the room and sit on their wall
	  door locked   TRY THE DOOR: a line, the tally goes up, the leaf ends
	                exactly where it started
	  door crack    the forced crack: the leaf swings, the light shows, then
	                both go back
	  door prep     PREP puts the tally back to 0
	  dryer         the Player gets BSDryerDir (the wall's normal) and a new
	                BSDryerBlast; a second press inside the cooldown is refused
	  soap          glitter on both hands; it wears off; the dryer blows it off
	  stall         the card reads DO NOT DISTURB / ON A CALL WITH TOKYO; a
	                knock gets a reply; occupied by a real sitter, the other one
	  terminal      the screen host is tagged, its Gui faces the room
	  copy          no exclamation marks anywhere, and nothing over the line
]]

local CollectionService = game:GetService("CollectionService")

local function bg(t) return t.needService("bathroomGags") end

local function override(t, tbl, key, value)
	local was = tbl[key]
	tbl[key] = value
	t.cleanup(function() tbl[key] = was end)
end

local function parts(inst: Instance): { BasePart }
	local out = {}
	if inst:IsA("BasePart") then table.insert(out, inst) end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(out, d) end
	end
	return out
end

-- the world box of a set of parts (transparent hosts left out)
local function boxOf(list: { BasePart }, svc: any): (Vector3?, Vector3?)
	local lo, hi
	for _, p in ipairs(list) do
		if p.Transparency < 0.99 then
			local a, b = svc.worldBox(p)
			lo = if lo then lo:Min(a) else a
			hi = if hi then hi:Max(b) else b
		end
	end
	return lo, hi
end

local function overlap(alo, ahi, blo, bhi, pad)
	pad = pad or 0
	return alo.X < bhi.X - pad and ahi.X > blo.X + pad and alo.Y < bhi.Y - pad and ahi.Y > blo.Y + pad
		and alo.Z < bhi.Z - pad and ahi.Z > blo.Z + pad
end

local function fittings(b): { [string]: Instance }
	return {
		door = b.door and b.door.model, dryer = b.dryer and b.dryer.model, terminal = b.terminal and b.terminal.model,
		soap = b.soap and b.soap.model, kevin = b.kevin, stall = b.stall and b.stall.card,
	}
end

local function hasBang(v, seen)
	seen = seen or {}
	if typeof(v) == "string" then return string.find(v, "!", 1, true) ~= nil end
	if typeof(v) ~= "table" or seen[v] then return false end
	seen[v] = true
	for _, x in pairs(v) do
		if hasBang(x, seen) then return true end
	end
	return false
end

return {
	suite = "BathroomGags",
	order = 41,
	tests = {
		{
			name = "built: six fittings, every part inert, all inside the bathroom",
			run = function(t)
				local s = bg(t)
				local b = s.built
				t.assert(b, "nothing was built")
				local B = s.BOX
				for name, inst in pairs(fittings(b)) do
					t.assert(inst and inst.Parent, name .. " missing")
					for _, p in ipairs(parts(inst)) do
						t.assert(p.Anchored, name .. ": " .. p.Name .. " is not anchored")
						t.eq(p.CanCollide, false, name .. ": " .. p.Name .. " CanCollide")
						t.eq(p.CanTouch, false, name .. ": " .. p.Name .. " CanTouch")
						local c = p.Position
						t.assert(c.X > B.x0 and c.X < B.x1 and c.Z > B.z0 and c.Z < B.z1 and c.Y > -0.5 and c.Y < 12,
							("%s: %s is outside the bathroom at %s"):format(name, p.Name, tostring(c)))
					end
				end
				for _, k in ipairs({ "door", "dryer", "soap", "stall" }) do
					t.assert(b[k].prompt and b[k].prompt:IsA("ProximityPrompt") and b[k].prompt.Enabled, k .. " has no live prompt")
				end
			end,
		},
		{
			name = "clear: no fitting overlaps a bathroom fixture or another fitting",
			run = function(t)
				local s = bg(t)
				local fit = fittings(s.built)
				local boxes = {}
				for name, inst in pairs(fit) do
					local lo, hi = boxOf(parts(inst), s)
					if lo then boxes[name] = { lo, hi } end
				end
				local fixtures = {}
				for _, n in ipairs({ "BTH_StallPanel", "BTH_StallDoor", "BTH_SinkBasin", "BTH_SinkPedestal", "BTH_MirrorFrame",
					"BTH_DispenserBody", "BTH_ToiletBowl", "BTH_ToiletCistern" }) do
					for _, p in ipairs(s._bathPart(n)) do
						local lo, hi = s.worldBox(p)
						table.insert(fixtures, { p:GetFullName(), lo, hi })
					end
				end
				t.assert(#fixtures > 0, "no BTH_ fixtures found to check against")
				for name, bx in pairs(boxes) do
					for _, f in ipairs(fixtures) do
						-- the hanger lives ON stall one's door: that one is allowed to touch it
						local allowed = name == "stall" and string.find(f[1], "BTH_StallDoor", 1, true) ~= nil
						if not allowed then
							t.assert(not overlap(bx[1], bx[2], f[2], f[3], 0.02), name .. " overlaps " .. f[1])
						end
					end
					for other, ob in pairs(boxes) do
						if other ~= name then
							t.assert(not overlap(bx[1], bx[2], ob[1], ob[2], 0.02), name .. " overlaps " .. other)
						end
					end
				end
			end,
		},
		{
			name = "walls: each wall fitting faces into the room and sits on its wall",
			run = function(t)
				local s = bg(t)
				local b = s.built
				local mid = Vector3.new((s.BOX.x0 + s.BOX.x1) / 2, 0, (s.BOX.z0 + s.BOX.z1) / 2)
				for name, frame in pairs({ door = b.door.frame, dryer = b.dryer.frame, terminal = b.terminal.frame,
					soap = b.soap.frame }) do
					local toRoom = Vector3.new(mid.X - frame.Position.X, 0, mid.Z - frame.Position.Z).Unit
					t.assert(frame.LookVector:Dot(toRoom) > 0.3, name .. " faces away from the room")
					t.near(frame.LookVector.Y, 0, 0.001, name .. " is tilted")
				end
				-- the door stands on the floor, the dryer at hand height
				t.near(b.door.frame.Position.Y, 0, 0.01, "the door's foot")
				t.near(b.dryer.frame.Position.Y, 3.9, 0.01, "the dryer's height")
				-- the sign over the mirror, the soap beside it, at the vanity's plane
				local mirror = s._bathPart("BTH_MirrorFrame")[1]
				if mirror then
					local lo, hi = s.worldBox(mirror)
					t.assert(b.kevin.Position.Y - b.kevin.Size.Y / 2 > hi.Y, "the sign overlaps the mirror")
					t.near(b.kevin.Position.X, (lo.X + hi.X) / 2, 0.05, "the sign is not centred over the mirror")
					t.assert(b.soap.frame.Position.X > hi.X, "the soap is not beside the mirror")
				end
			end,
		},
		{
			name = "door locked: a line, the tally goes up, the leaf ends where it started",
			run = function(t)
				local s = bg(t)
				local d = s.built.door
				local before = {}
				for i, p in ipairs(d.moving) do before[i] = p.CFrame end
				local n0 = s.attempts
				local rec = s:tryDoor(nil, { skipReach = true, force = true, wait = true })
				t.assert(rec, "tryDoor refused")
				t.eq(rec.crack, false, "a plain try cracked the door")
				t.eq(s.attempts, n0 + 1, "the tally")
				t.eq(d.count.Text, tostring(n0 + 1), "the tally plate")
				t.assert(string.sub(rec.line, 1, 7) == "Locked.", "the line: " .. tostring(rec.line))
				t.assert(rec.done, "the rattle never finished")
				for i, p in ipairs(d.moving) do
					t.assert((p.Position - before[i].Position).Magnitude < 1e-3, p.Name .. " did not come back")
				end
				t.eq(d.glow.Transparency, 1, "the light shows on a plain try")
			end,
		},
		{
			name = "door crack: the leaf swings, the light shows, both go back",
			run = function(t)
				local s = bg(t)
				local d = s.built.door
				override(t, (t.Config.BATHROOM_GAGS or {}).DOOR or {}, "CRACK_SECONDS", 0.3)
				local leaf = d.moving[1]
				local shut = leaf.CFrame
				local rec = s:tryDoor(nil, { crack = true, skipReach = true, force = true })
				t.assert(rec and rec.crack, "the forced crack did not crack")
				t.waitFor(function() return (leaf.Position - shut.Position).Magnitude > 0.05 end, 2, "the leaf never moved")
				t.eq(d.glow.Transparency, 0, "no light behind the leaf")
				t.assert(d.light.Enabled, "the light is off")
				-- it opens INTO the room
				local mid = Vector3.new(40.5, 0, 30.5)
				t.assert((leaf.Position - shut.Position):Dot(mid - shut.Position) > 0, "the leaf swung into the wall")
				t.waitFor(function() return rec.done end, 4, "the crack never shut")
				t.assert((leaf.Position - shut.Position).Magnitude < 1e-3, "the leaf did not shut")
				t.eq(d.glow.Transparency, 1, "the light stayed on")
				t.eq(d.light.Enabled, false, "the PointLight stayed on")
			end,
		},
		{
			name = "door prep: PREP puts the tally back to 0",
			run = function(t)
				local s = bg(t)
				s:tryDoor(nil, { skipReach = true, force = true, wait = true })
				t.assert(s.attempts > 0, "no attempt counted")
				s:onPhase(t.Config.PHASE.PREP)
				t.eq(s.attempts, 0, "the tally after PREP")
				t.eq(s.built.door.count.Text, "0", "the plate after PREP")
			end,
		},
		{
			name = "dryer: the blast direction and counter on the Player; the cooldown holds",
			run = function(t)
				local s = bg(t)
				local plr = t.needCharacter()
				local n0 = tonumber(plr:GetAttribute("BSDryerBlast")) or 0
				s.cool["dry:" .. plr.Name] = nil
				local rec = s:dry(plr, { skipReach = true })
				t.assert(rec, "the dryer refused")
				t.eq(plr:GetAttribute("BSDryerBlast"), n0 + 1, "BSDryerBlast")
				local dir = plr:GetAttribute("BSDryerDir")
				t.assert(typeof(dir) == "Vector3", "no BSDryerDir")
				t.near(dir.Magnitude, 1, 1e-3, "BSDryerDir is not a unit vector")
				t.near(dir.Y, 0, 1e-3, "the blast points up or down")
				t.assert(dir:Dot(s.built.dryer.frame.LookVector) > 0.99, "the blast is not away from the wall")
				t.eq(s:dry(plr, { skipReach = true }), nil, "a second press inside the cooldown")
				t.cleanup(function() s.cool["dry:" .. plr.Name] = nil end)
			end,
		},
		{
			name = "soap: glitter on both hands, it wears off, the dryer blows it off",
			run = function(t)
				local s = bg(t)
				local plr, char = t.needCharacter()
				local rec = s:soap(plr, { skipReach = true, force = true, seconds = 0.6 })
				t.assert(rec, "the soap refused")
				t.eq(rec.emitters, 2, "glitter emitters (one a hand)")
				local found = 0
				for _, h in ipairs(s.hands(char)) do
					if h:FindFirstChild("BGG_Glitter") then found += 1 end
				end
				t.eq(found, 2, "hands with glitter")
				t.waitFor(function() return s.glitter[plr.Name] == nil end, 3, "the glitter never wore off")
				for _, h in ipairs(s.hands(char)) do
					t.eq(h:FindFirstChild("BGG_Glitter"), nil, "glitter left on " .. h.Name)
				end
				-- again, then the dryer
				s:soap(plr, { skipReach = true, force = true, seconds = 30 })
				local d = s:dry(plr, { skipReach = true, force = true })
				t.assert(d and d.glitterGone, "the dryer did not take the glitter")
				t.eq(s.glitter[plr.Name], nil, "glitter after the dryer")
				t.cleanup(function() s:_clearGlitter(plr.Name) end)
			end,
		},
		{
			name = "stall: the card, a reply to a knock, the real-sitter line",
			run = function(t)
				local s = bg(t)
				local st = s.built.stall
				t.assert(st, "stall one was not dressed")
				local g = st.card:FindFirstChildOfClass("SurfaceGui")
				t.eq(g and g:FindFirstChild("Line1") and g.Line1.Text, "DO NOT DISTURB", "the card's first line")
				t.eq(g and g:FindFirstChild("Line2") and g.Line2.Text, "ON A CALL WITH TOKYO", "the card's second line")
				local rec = s:knock(nil, { skipReach = true, force = true, now = true })
				t.assert(rec and rec.sent, "no reply")
				if not rec.real then
					t.assert(table.find(s.KNOCK_REPLIES, rec.reply) ~= nil
						or table.find(((t.Config.BATHROOM_GAGS or {}).STALL or {}).REPLIES or {}, rec.reply) ~= nil,
						"an unknown reply: " .. tostring(rec.reply))
				end
				-- with the stall's own seat occupied, the reply is the real one
				local seat = s:_stallSeat()
				if not seat then t.skip("no toilet seat found in stall one (Interactables builds them)") end
				local _, _, root, hum = t.needCharacter()
				local was = root.CFrame
				t.cleanup(function()
					pcall(function()
						local SeatSafe = require(game:GetService("ServerScriptService").Server.Services.SeatSafe) :: any
						SeatSafe.standUp(hum)
						root.CFrame = was
					end)
				end)
				t.sitIn(seat, hum, root, 3, "could not sit in stall one")
				t.assert(s:stallOccupied(), "occupied not seen")
				local r2 = s:knock(nil, { skipReach = true, force = true, now = true })
				t.eq(r2.real, true, "the knock did not notice the sitter")
				s:_syncMurmur()
				t.eq(st.murmur, nil, "the murmur plays over a real sitter")
			end,
		},
		{
			name = "terminal: the screen host is tagged and its Gui faces the room",
			run = function(t)
				local s = bg(t)
				local tm = s.built.terminal
				t.assert(CollectionService:HasTag(tm.screen, s.TERMINAL_TAG), "the screen is not tagged")
				t.eq(tm.gui.Face, Enum.NormalId.Front, "the Gui's face")
				t.eq(tm.gui.SizingMode, Enum.SurfaceGuiSizingMode.PixelsPerStud, "the Gui's sizing")
				t.assert(tm.screen.CFrame.LookVector:Dot(tm.frame.LookVector) > 0.99, "the screen does not face the room")
				t.assert(tm.gui:GetAttribute("BSRows") >= 1, "no rows")
			end,
		},
		{
			name = "copy: no exclamation marks, the sign's lines",
			run = function(t)
				local s = bg(t)
				t.eq(hasBang({ s.DOOR_LINES, s.DRY_LINES, s.SOAP_LINES, s.KNOCK_REPLIES, t.Config.BATHROOM_GAGS }), false,
					"an exclamation mark in the copy")
				local g = s.built.kevin:FindFirstChildOfClass("SurfaceGui")
				local f = g and g:FindFirstChildOfClass("Frame")
				t.eq(f and f.Line1.Text, "EMPLOYEES MUST WASH HANDS", "the sign's first line")
				t.eq(f and f.Line2.Text, "ESPECIALLY YOU, KEVIN", "the sign's second line")
				t.eq(s.built.door.header:FindFirstChildOfClass("SurfaceGui").Text.Text, "EXECUTIVE WASHROOM", "the header")
				t.eq(s.built.door.plate:FindFirstChildOfClass("SurfaceGui").Text.Text, "KEY HOLDERS ONLY", "the plate")
			end,
		},
	},
}
