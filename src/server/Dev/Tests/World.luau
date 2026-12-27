--!nonstrict
--[[
	World — the placed geometry and the libraries every scene clones from.

	The second place was found on 2026-09-29 with an EMPTY ServerStorage: no
	PropLibrary, no rigs, no officer. Every scene would have warned once and
	done nothing, and the office would have read as quiet rather than broken.
	These tests make that loud. They read the datamodel only; nothing is
	moved, cloned or started.
]]

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Every prop a server script clones out of PropLibrary by name.
local PROPS = {
	-- the pool party (SetPieces POOL_SPOTS) and the bull's glasses
	"UMB_Parasol", "LNG_Lounger", "FLM_Flamingo", "RNG_RingFloat", "BAL_BeachBall", "COO_Cooler",
	"SUN_Sunglasses",
	-- the chimp, the goldfish, the wet floor, the bathroom
	"CHM_Chimp", "TIE_Tie", "FSH_Goldfish", "MOP_Mop", "WET_Sign", "SGN_OutOfOrder", "CON_Cone",
	-- the ending
	"BOT_FBIBoat",
}
-- Every rig in ServerStorage.SetPieces something spawns.
local RIGS = { "SEC_Agent", "SET_Officer", "INT_Intern", "BROADCAST_Set" }
-- What the interns are allowed to knock over (SetPieces CHAOS_ACTS).
local CHAOS = { "TRC_Bin", "PLT_PottedPlant", "FAN_DeskFan", "CLC_Calculator", "MSE_Mouse" }

local function furnishings()
	local map = workspace:FindFirstChild("BrokeStreet_Map")
	return map, map and map:FindFirstChild("Furnishings")
end

return {
	suite = "World",
	order = 15,
	tests = {
		{
			name = "PropLibrary has every prop the scenes clone",
			run = function(t)
				local lib = ServerStorage:FindFirstChild("PropLibrary")
				t.assert(lib, "ServerStorage.PropLibrary is missing — every colour scene is inert")
				local missing = {}
				for _, name in ipairs(PROPS) do
					if not lib:FindFirstChild(name) then table.insert(missing, name) end
				end
				t.assert(#missing == 0, "PropLibrary is missing: " .. table.concat(missing, ", "))
				-- the goldfish joke is a Destroy on ONE part
				local bowl = lib:FindFirstChild("FSH_Goldfish")
				t.assert(bowl:FindFirstChild("FSH_Fish", true), "FSH_Goldfish has no FSH_Fish part to eat")
				local glasses = lib:FindFirstChild("SUN_Sunglasses")
				t.assert(glasses:FindFirstChild("SUN_Lenses", true), "SUN_Sunglasses has no SUN_Lenses part")
				t.log(#lib:GetChildren() .. " props in the library")
			end,
		},
		{
			name = "ServerStorage.SetPieces has every rig",
			run = function(t)
				local rigs = ServerStorage:FindFirstChild("SetPieces")
				t.assert(rigs, "ServerStorage.SetPieces is missing — no visitors, no interns, no entourage")
				local missing = {}
				for _, name in ipairs(RIGS) do
					if not rigs:FindFirstChild(name) then table.insert(missing, name) end
				end
				t.assert(#missing == 0, "missing rigs: " .. table.concat(missing, ", "))
				for _, name in ipairs({ "SEC_Agent", "SET_Officer", "INT_Intern" }) do
					local m = rigs:FindFirstChild(name)
					t.assert(m:FindFirstChildOfClass("Humanoid"), name .. " has no Humanoid")
					t.assert(m:FindFirstChild("HumanoidRootPart"), name .. " has no HumanoidRootPart")
				end
			end,
		},
		{
			name = "the ending props are published to the client",
			run = function(t)
				local out = ReplicatedStorage:FindFirstChild("SetPieceModels")
				t.assert(out, "ReplicatedStorage.SetPieceModels is missing")
				local boat = out:FindFirstChild("BOT_FBIBoat")
				t.assert(boat, "BOT_FBIBoat was not published — the FBI ending renders with no boat")
				-- Alerts frames the shot off these two, not typed-in numbers
				t.assert(boat:FindFirstChild("BOT_Hull", true), "BOT_FBIBoat has no BOT_Hull")
				t.assert(boat:FindFirstChild("BOT_Motors", true), "BOT_FBIBoat has no BOT_Motors")
				t.assert(out:FindFirstChild("BROADCAST_Set"), "BROADCAST_Set was not published — the TV cannot cut over")
			end,
		},
		{
			name = "the floor has four stations with desk tops and seats",
			run = function(t)
				local _, furn = furnishings()
				t.assert(furn, "Workspace.BrokeStreet_Map.Furnishings missing")
				local stations = 0
				local lines = {}
				for _, c in ipairs(furn:GetChildren()) do
					if c:IsA("Model") and c.Name:match("^TraderStation_") then
						stations += 1
						local top = c:FindFirstChild("DSK_Top", true)
						local seat = c:FindFirstChild("CHR_VehicleSeat", true)
						t.assert(top and top:IsA("BasePart"), c.Name .. " has no DSK_Top part")
						t.assert(top.Anchored, c.Name .. ".DSK_Top is not anchored (pens and bowls are framed off it)")
						t.assert(seat and seat:IsA("VehicleSeat"), c.Name .. " has no CHR_VehicleSeat")
						table.insert(lines, ("%s top=%.3f"):format(c.Name, top.Position.Y + top.Size.Y / 2))
					end
				end
				t.log(table.concat(lines, "; "))
				t.eq(stations, 4, "TraderStation count")
			end,
		},
		{
			name = "the lift, the bull's face and the chaos targets are placed",
			run = function(t)
				local map, furn = furnishings()
				t.assert(furn, "Furnishings missing")
				local elv = furn:FindFirstChild("ELV_Elevator")
				t.assert(elv, "ELV_Elevator missing — visitors appear at a hard-coded spot")
				t.assert(elv:FindFirstChild("ELV_DoorL", true) and elv:FindFirstChild("ELV_DoorR", true), "lift doors missing")
				local bull = map:FindFirstChild("BUL_BullStatue", true)
				t.assert(bull, "BUL_BullStatue missing")
				t.assert(bull:FindFirstChild("BUL_Face", true), "BUL_Face missing — no sunglasses")
				local counts, total = {}, 0
				for _, d in ipairs(map:GetDescendants()) do
					if d:IsA("Model") and table.find(CHAOS, d.Name) then
						counts[d.Name] = (counts[d.Name] or 0) + 1
						total += 1
					end
				end
				t.log("chaos targets:", counts)
				-- measured 2026-09-29: "9 of 18 disturbed"
				t.assert(total >= 10, "only " .. total .. " things for the interns to knock over (was 18)")
			end,
		},
		{
			name = "every service the suites drive is wired",
			run = function(t)
				local missing = {}
				for _, name in ipairs({ "fortune", "calls", "trade", "bank", "round", "market", "heat", "news",
					"setPieces", "events", "shop", "save", "interact", "stunts", "party", "arrest" }) do
					if t.svc[name] == nil then table.insert(missing, name) end
				end
				-- a nil here is a service whose constructor threw inside Main's pcall
				t.assert(#missing == 0, "svc is missing: " .. table.concat(missing, ", ") .. " (see the [Main] warnings at boot)")
			end,
		},
		{
			-- batch 12 (2026-10-04): the October Parts placeholders, as meshes;
			-- each clones into its Parts builder's frame (shared/PropMesh)
			name = "batch 12: the October placeholders are Blender meshes and land in their builders' frames",
			run = function(t)
				local PropMesh = require(game:GetService("ReplicatedStorage").Shared.PropMesh)
				for _, n in ipairs({ "VER_Vera", "RCN_Raccoon", "GRR_Bear", "SPH_Phone", "EZC_Crown", "CUF_Cuff",
					"FLK_Forklift", "MNG_Mango", "MNG_Knife", "MNG_Table", "SNK_Can", "WOB_WhiteOut", "SHD_Rim",
					"SHD_Bridge", "BNK_NoteStack", "SPK_Pumpkin", "TTS_Easel" }) do
					t.assert(PropMesh.has(n), "PropLibrary." .. n .. " is missing (batch 12)")
				end
				-- frames: the reference parts where the Parts builders put them
				local function at(name: string, ref: string, refAt: Vector3, part: string, want: Vector3, tol: number)
					local m = PropMesh.clone(name, ref, refAt)
					t.assert(m, name .. " did not clone")
					local p = m:FindFirstChild(part, true) :: BasePart
					local got = m:GetPivot():PointToObjectSpace(p.Position)
					t.log(("%s.%s at %s"):format(name, part, tostring(got)))
					t.assert((got - want).Magnitude < tol, ("%s.%s is at %s, not %s"):format(name, part, tostring(got), tostring(want)))
					local lo = math.huge
					for _, q in ipairs(PropMesh.parts(m)) do lo = math.min(lo, q.Position.Y - q.Size.Y / 2) end
					m:Destroy()
					return lo
				end
				-- the raccoon faces -Z (his nose in front of his head), soles on 0
				-- OCT6 F3b: the rebuilt raccoon (has RCN_Muzzle) is framed from
				-- its nose; its body sits behind the nose, soles on 0
				local tplR = PropMesh.template("RCN_Raccoon")
				local lo
				if tplR and tplR:FindFirstChild("RCN_Muzzle", true) then
					lo = at("RCN_Raccoon", "RCN_Nose", Vector3.new(0, 0.52, -1.255), "RCN_Body", Vector3.new(0, 0.601, -0.18), 0.08)
				else
					lo = at("RCN_Raccoon", "RCN_Head", Vector3.new(0, 1.33, -0.82), "RCN_Nose", Vector3.new(0, 1.21, -1.37), 0.08)
				end
				t.near(lo, 0, 0.03, "the raccoon's soles")
				lo = at("GRR_Bear", "GRR_BearHead", Vector3.new(0, 2.28, 0), "GRR_BearMuzzle", Vector3.new(0, 2.16, -0.4), 0.08)
				t.near(lo, 0, 0.03, "the bear's soles")
				lo = at("FLK_Forklift", "FLK_Wheels", Vector3.new(0, 0.7, 0.25), "FLK_Forks", Vector3.new(0, 0.79, -4.2), 0.08)
				t.near(lo, 0, 0.03, "the forklift's wheels")
				at("TTS_Easel", "TTS_EaselBoard", Vector3.new(0, 3.426, 0), "TTS_EaselTray", Vector3.new(0, 1.785, 0.055), 0.08)
			end,
		},
		{
			name = "the cigar, the cheque, the brick phone and the streak board are Blender meshes",
			run = function(t)
				local lib = ServerStorage:FindFirstChild("PropLibrary")
				t.assert(lib, "no PropLibrary")
				for _, n in ipairs({ "CGR_Cigar", "CHQ_Cheque", "BRK_BrickPhone", "BBH_StreakBoard" }) do
					t.assert(lib:FindFirstChild(n), "PropLibrary." .. n .. " is missing (batch 11)")
				end
				local tools = ServerStorage:FindFirstChild("BrokeStreet_Tools")
				t.assert(tools, "no BrokeStreet_Tools")
				local function meshes(tool)
					local n = 0
					for _, d in ipairs(tool:GetDescendants()) do
						if d:IsA("MeshPart") then n += 1 end
					end
					return n
				end
				-- the cigar keeps the three things the client reaches for
				local cigar = tools:FindFirstChild("CGR_Cigar")
				t.assert(cigar and meshes(cigar) >= 4, "the cigar is not the mesh")
				local ember = cigar:FindFirstChild("CGR_Ember")
				-- THE RESKIN (2026-10-11): a chocolate cigar. CGR_Ember keeps its
				-- name and its Tip (the sparkle hangs there) but is a gold-foil
				-- twist: not Neon, no CGR_Glow, nothing about it is lit.
				t.assert(ember and ember:IsA("MeshPart"), "no CGR_Ember mesh")
				t.assert(ember:FindFirstChild("Tip"), "the foil twist has no Tip")
				t.assert(ember.Material ~= Enum.Material.Neon, "CGR_Ember is still Neon (lit)")
				t.assert(not cigar:FindFirstChildWhichIsA("PointLight", true), "the chocolate cigar still has a glow")
				t.assert(not cigar:FindFirstChildWhichIsA("Smoke", true) and not cigar:FindFirstChildWhichIsA("Fire", true),
					"the chocolate cigar smokes")
				t.eq(cigar:GetAttribute("BSLabel"), "Chocolate Cigar", "the cigar's hotbar label")
				local body = cigar:FindFirstChild("CGR_Body") :: BasePart
				t.assert(body and body.Color == require(game:GetService("ReplicatedStorage").Shared.SafeProps).CHOCOLATE,
					"CGR_Body is not chocolate")
				local handle = cigar:FindFirstChild("Handle")
				local tipX = handle.CFrame:PointToObjectSpace(ember.Tip.WorldPosition).X
				t.log(("cigar: %d meshes, tip at x %.3f from the handle"):format(meshes(cigar), tipX))
				t.assert(tipX < -0.2, "the tip is not at the lit end")
				-- the cheque: mesh round an invisible text board that is in front of it
				local chq = tools:FindFirstChild("CHQ_Cheque")
				t.assert(chq and meshes(chq) >= 5, "the cheque is not the mesh")
				local board = chq:FindFirstChild("CHQ_Board")
				t.assert(board and board.Transparency == 1 and board:FindFirstChild("Face_Front"), "no invisible text board")
				local deepest = 0
				for _, d in ipairs(chq:GetChildren()) do
					if d:IsA("MeshPart") then
						local h = d.Size / 2
						for _, sx in ipairs({ -1, 1 }) do for _, sy in ipairs({ -1, 1 }) do for _, sz in ipairs({ -1, 1 }) do
							local w = d.CFrame:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
							deepest = math.max(deepest, math.abs(board.CFrame:PointToObjectSpace(w).Z))
						end end end
					end
				end
				t.log(("cheque: text plane %.3f, deepest mesh detail %.3f"):format(board.Size.Z / 2, deepest))
				t.assert(deepest < board.Size.Z / 2, "a cheque detail pokes through the text")
				-- the brick phone
				local phone = tools:FindFirstChild("BRK_BrickPhone")
				t.assert(phone and phone:FindFirstChild("BRK_Shell") and meshes(phone) >= 8, "the brick phone is not the mesh")
				-- the streak board, on the wall, with a face for the client
				local map = workspace:FindFirstChild("BrokeStreet_Map") or workspace
				local placed = 0
				for _, d in ipairs(workspace:GetDescendants()) do
					if d.Name == "BBH_StreakBoard" and d:IsA("Model") then
						placed += 1
						local screen = d:FindFirstChild("BBH_StreakScreen", true)
						local face = d:FindFirstChild("BBH_StreakFace", true)
						t.assert(screen and screen:IsA("MeshPart"), "streak board " .. placed .. " is not the mesh")
						t.assert(face and face.Transparency == 1, "streak board " .. placed .. " has no BBH_StreakFace")
						local off = face.CFrame:PointToObjectSpace(screen.Position)
						t.log(("streak board %d: face %.1f x %.1f, screen offset %s, top y %.2f"):format(placed,
							face.Size.X, face.Size.Y, t.fmt(off), d:GetBoundingBox().Y + select(2, d:GetBoundingBox()).Y / 2))
						t.assert(math.abs(off.X) < 0.05 and math.abs(off.Y) < 0.05, "the face is not over the screen")
						t.assert(face.Size.X > 5 and face.Size.Y > 2, ("the face is %.2f x %.2f, not the screen's 5.6 x 2.6"):format(face.Size.X, face.Size.Y))
						t.assert(off.Z > 0, "the face is behind the screen")
						local top = d:GetBoundingBox().Y + select(2, d:GetBoundingBox()).Y / 2
						t.assert(top < 12, ("the board pokes through the ceiling (top %.2f)"):format(top))
					end
				end
				t.assert(placed >= 1, "no streak board placed in " .. map.Name)
			end,
		},
		{
			name = "the first-run tutorial flag is a saved setting: 0 until seen, then 1",
			run = function(t)
				local save = t.needService("save")
				local plr = game:GetService("Players"):GetPlayers()[1]
				t.assert(plr, "no player to read a profile from")
				local view = t.waitFor(function()
					local v = save:view(plr)
					return v.loaded and v or nil
				end, 10, "the profile never loaded")
				local was = view.settings.tutorial
				t.assert(was == 0 or was == 1, "settings.tutorial is " .. tostring(was))
				local ok, msg = save:setSetting(plr, "tutorial", 1)
				t.assert(ok, "setSetting(tutorial, 1): " .. tostring(msg))
				t.eq(save:view(plr).settings.tutorial, 1, "after seeing it")
				-- and back as it was, so this test does not hide it from a first run
				save:setSetting(plr, "tutorial", was)
			end,
		},
	},
}
