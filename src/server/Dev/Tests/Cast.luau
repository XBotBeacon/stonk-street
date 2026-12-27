--!nonstrict
--[[
	Cast — NpcFactory's templates (Services/NpcFactory.luau) and its
	costumes, measured.

	The claims:
	  install    every template is in ServerStorage.SetPieces within 20 s of
	             install() (Main calls it at boot; calling it again is a no-op),
	             none failed, none came out degraded
	  the rigs   R15 (ServerStorage.COP_Officer alone stays R6), with EXACTLY
	             the Accessory children the description asked for (the
	             SetAccessories gotcha drops the rigid ones silently, so a
	             count is the only proof), a dynamic head (Head is a MeshPart
	             with FaceControls), no scripts, no name or health over the
	             head, a transparent root, no accessory handle that collides,
	             and no WalkAnim / IdleAnim (R15 rigs use the consumers' R15
	             defaults)
	             SET_Officer (the cap, badge and belt are parts) and
	             NPC_Plumber (classic overalls and a head) wear NO
	             accessories by design: their expected count is 0, and the
	             officer's kit is checked part by part instead
	  interns    2.35 +-0.1 studs head-top to soles, and HipHeight matching
	             their legs (a full-size hip height would float them)
	  pitchman   RightHand + RightUpperArm.RightShoulder (Interactables lifts
	             that joint and welds the pen to that hand), nothing held
	  hype man   a sign board carrying SignText, and setSign changes it
	  costumes   costume(kind) describes every kind; applyCostume on a probe
	             character adds exactly the costume's accessories (or swaps
	             the head), and the restore puts back the original count and
	             head — including an accessory that was NOT in the
	             description (Wardrobe's kind)
	  the sheet  NpcContactSheet.build stands every template and every
	             costume mannequin up, labelled at TextSize >= 16

	The factory is required from the ORIGINAL ModuleScript, not a clone:
	require caches by identity, so this is the same instance Main installed
	from, and install() stays idempotent. The contact sheet (stateless) is
	required from a clone so an edited copy is what runs.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

-- the runner loads this from a clone parented to Server.Dev
local DEV = script.Parent

local INSTALL_WAIT = 20

local REQUIRED = {
	"SEC_Agent", "SET_Officer", "INT_Intern", "INT_Intern_2", "INT_Intern_3",
	"NPC_Waiter", "NPC_Bodyguard", "NPC_Pitchman", "NPC_Plumber", "NPC_Courier",
	"NPC_HypeMan", "NPC_HypeMan_2", "NPC_HypeMan_3", "NPC_HypeMan_4",
	"NPC_BottleGirl", "NPC_BottleGirl_2", "NPC_BottleGirl_3", "NPC_Sunbather",
	-- OCT6 F6
	"NPC_TeddyBear", "NPC_Hazmat", "NPC_Hazmat_2", "INT_Worm", "INT_Handstand", "INT_Frolic", "INT_Furry",
}

-- by base name (a variant's "_2" stripped)
local EXPECT = {
	SEC_Agent      = { acc = 4, parts = { "SEC_LanyardCard", "SEC_LanyardBand", "SEC_LanyardStrap" } },
	-- OCT6 F6: the owner's police hat + vest (the Parts cap and badge stand down)
	SET_Officer    = { acc = 2, parts = { "COP_Belt", "COP_Buckle", "COP_Cuffs" } },
	NPC_TeddyBear  = { acc = 0 },
	NPC_Hazmat     = { acc = 1 },
	INT_Intern     = { min = 1, max = 2, height = 2.35 },
	NPC_Waiter     = { acc = 1 },
	NPC_Bodyguard  = { acc = 3 },
	NPC_Pitchman   = { acc = 3 },
	NPC_Plumber    = { acc = 0 },
	NPC_Courier    = { min = 2, max = 3 },
	NPC_HypeMan    = { min = 2, max = 3, parts = { "HYP_SignBoard", "HYP_SignStick" } },
	NPC_BottleGirl = { min = 2, max = 3 },
	NPC_Sunbather  = { acc = 3 },
}

local BODY = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot" }

local function baseName(name: string): string
	local b = string.gsub(name, "_%d+$", "")
	return b
end

local function factory(t)
	local server = ServerScriptService:FindFirstChild("Server")
	local services = server and server:FindFirstChild("Services")
	local m = services and services:FindFirstChild("NpcFactory")
	t.assert(m and m:IsA("ModuleScript"), "Server.Services.NpcFactory is missing")
	local ok, mod = pcall(require, m)
	t.assert(ok and type(mod) == "table", "NpcFactory failed to load: " .. tostring(mod))
	return mod
end

local function setPieces()
	return ServerStorage:FindFirstChild("SetPieces")
end

-- install (idempotent) and wait for it; returns the factory and the folder
local function installed(t)
	local F = factory(t)
	F.install()
	t.waitFor(function()
		local f = setPieces()
		return f and f:GetAttribute("NpcFactoryDone") == true
	end, INSTALL_WAIT, "NpcFactory never finished installing")
	return F, setPieces()
end

local function accessories(m: Instance): number
	local n = 0
	for _, c in ipairs(m:GetChildren()) do
		if c:IsA("Accessory") then n += 1 end
	end
	return n
end

local function yRange(p: BasePart): (number, number)
	local cf, h = p.CFrame, p.Size / 2
	local lo, hi = math.huge, -math.huge
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local y = (cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)).Y
				lo = math.min(lo, y)
				hi = math.max(hi, y)
			end
		end
	end
	return lo, hi
end

local function bodyHeight(m: Model): number
	local lo, hi = math.huge, -math.huge
	for _, n in ipairs(BODY) do
		local p = m:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			local a, b = yRange(p)
			lo = math.min(lo, a)
			hi = math.max(hi, b)
		end
	end
	return if lo == math.huge then 0 else hi - lo
end

-- every template the factory says it builds, each with its expectation
local function eachTemplate(t, F, folder, fn)
	for _, name in ipairs(F.names()) do
		local m = folder:FindFirstChild(name)
		t.assert(m and m:IsA("Model"), name .. " is not in ServerStorage.SetPieces")
		fn(name, m, EXPECT[baseName(name)] or {})
	end
end

-- A plain R15 with a classic shirt, two rigid accessories and one extra
-- accessory that is NOT in its description (what Wardrobe adds).
local function probe(t)
	local desc = Instance.new("HumanoidDescription")
	desc.Shirt = 15965613221
	desc:SetAccessories({
		{ AssetId = 91371384982660, AccessoryType = Enum.AccessoryType.Hair, IsLayered = false },
		{ AssetId = 9186842626, AccessoryType = Enum.AccessoryType.Face, IsLayered = false },
	}, true)
	local ok, m = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	desc:Destroy()
	t.assert(ok and m, "could not build a probe character: " .. tostring(m))
	m.Name = "BS_CastProbe"
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	t.cleanup(function()
		m:Destroy()
	end)
	m:PivotTo(CFrame.new(0, 520, -700))
	local root = m:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = true end
	m.Parent = Workspace
	local hum = m:FindFirstChildOfClass("Humanoid")
	t.assert(hum, "the probe has no Humanoid")

	local extra = Instance.new("Accessory")
	extra.Name = "BS_ProbeExtra"
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.4, 0.4)
	handle.CanCollide = false
	handle.Massless = true
	local att = Instance.new("Attachment")
	att.Name = "HatAttachment"
	att.Parent = handle
	handle.Parent = extra
	hum:AddAccessory(extra)
	return m, hum
end

return {
	suite = "Cast",
	order = 16,
	tests = {
		{
			name = "install publishes every template into ServerStorage.SetPieces",
			timeout = 40,
			run = function(t)
				local F, folder = installed(t)
				local failed = tostring(folder:GetAttribute("NpcFactoryFailed") or "")
				t.log(("%s built in %s ms; failed: %s"):format(tostring(folder:GetAttribute("NpcFactoryBuilt")),
					tostring(folder:GetAttribute("NpcFactoryMs")), if failed == "" then "none" else failed))
				local missing = {}
				for _, name in ipairs(REQUIRED) do
					if not folder:FindFirstChild(name) then table.insert(missing, name) end
				end
				for _, name in ipairs(F.names()) do
					local m = folder:FindFirstChild(name)
					if not (m and m:GetAttribute("NpcFactory") == true) then
						table.insert(missing, name .. " (not the factory's)")
					end
				end
				t.assert(#missing == 0, "missing: " .. table.concat(missing, ", "))
				t.assert(failed == "", "failed: " .. failed)
				local degraded = {}
				for _, name in ipairs(F.names()) do
					local m = folder:FindFirstChild(name)
					if m:GetAttribute("NpcDegraded") or m:GetAttribute("NpcAccessoryMismatch") then
						table.insert(degraded, name .. " " .. tostring(m:GetAttribute("NpcAccessoryMismatch") or "bare"))
					end
				end
				t.assert(#degraded == 0, "built short: " .. table.concat(degraded, ", "))
				local cop = ServerStorage:FindFirstChild("COP_Officer")
				t.assert(cop and cop:IsA("Model"), "ServerStorage.COP_Officer (the arrest) is missing")
				local hum = cop:FindFirstChildOfClass("Humanoid")
				t.assert(hum and hum.RigType == Enum.HumanoidRigType.R6, "COP_Officer is no longer the approved R6 rig")
				t.assert(cop:GetAttribute("NpcFactory") == nil, "COP_Officer was replaced — it must stay as it is")
			end,
		},
		{
			name = "every template is R15 with exactly the accessories its spec asks for",
			timeout = 40,
			run = function(t)
				local F, folder = installed(t)
				local bad, lines = {}, {}
				eachTemplate(t, F, folder, function(name, m, e)
					local hum = m:FindFirstChildOfClass("Humanoid")
					if not hum then
						table.insert(bad, name .. ": no Humanoid")
						return
					end
					if hum.RigType ~= Enum.HumanoidRigType.R15 then table.insert(bad, name .. ": not R15") end
					local n = accessories(m)
					local asked = m:GetAttribute("NpcAccessories")
					table.insert(lines, name .. "=" .. n)
					if n ~= asked then table.insert(bad, ("%s: %d accessories, the description asked for %s"):format(name, n, tostring(asked))) end
					if e.acc and n ~= e.acc then table.insert(bad, ("%s: %d accessories, spec %d"):format(name, n, e.acc)) end
					if e.min and n < e.min then table.insert(bad, ("%s: %d accessories, spec at least %d"):format(name, n, e.min)) end
					if e.max and n > e.max then table.insert(bad, ("%s: %d accessories, spec at most %d"):format(name, n, e.max)) end
					for _, p in ipairs(e.parts or {}) do
						local part = m:FindFirstChild(p, true)
						if not (part and part:IsA("BasePart")) then
							table.insert(bad, name .. ": no " .. p)
						elseif not part:FindFirstChildOfClass("Weld") then
							table.insert(bad, name .. "." .. p .. " is not welded")
						end
					end
				end)
				t.log(table.concat(lines, " "))
				t.assert(#bad == 0, table.concat(bad, "; "))
			end,
		},
		{
			name = "every template has a dynamic head",
			timeout = 40,
			run = function(t)
				local F, folder = installed(t)
				local bad = {}
				eachTemplate(t, F, folder, function(name, m)
					local head = m:FindFirstChild("Head")
					if not (head and head:IsA("MeshPart")) then
						table.insert(bad, name .. ": Head is not a MeshPart")
					elseif not head:FindFirstChildOfClass("FaceControls") then
						table.insert(bad, name .. ": Head has no FaceControls")
					end
				end)
				t.assert(#bad == 0, table.concat(bad, "; "))
			end,
		},
		{
			name = "every rig is quiet: no scripts, no name, no health, no colliding handle",
			timeout = 40,
			run = function(t)
				local F, folder = installed(t)
				local bad = {}
				eachTemplate(t, F, folder, function(name, m)
					local hum = m:FindFirstChildOfClass("Humanoid")
					if hum then
						if hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then table.insert(bad, name .. " shows its name") end
						if hum.HealthDisplayType ~= Enum.HumanoidHealthDisplayType.AlwaysOff then table.insert(bad, name .. " shows its health") end
					end
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("LuaSourceContainer") then table.insert(bad, name .. " has script " .. d.Name) end
					end
					local root = m:FindFirstChild("HumanoidRootPart")
					if not (root and root:IsA("BasePart")) then
						table.insert(bad, name .. " has no HumanoidRootPart")
					elseif root.Transparency < 1 then
						table.insert(bad, name .. "'s root is visible")
					end
					for _, acc in ipairs(m:GetChildren()) do
						if acc:IsA("Accessory") then
							local h = acc:FindFirstChild("Handle")
							if h and h:IsA("BasePart") and h.CanCollide then table.insert(bad, name .. "." .. acc.Name .. " handle collides") end
						end
					end
					-- OCT6 F6: the animation-pack interns are the only ones that do
					if m:GetAttribute("AnimPack") == nil and (m:GetAttribute("WalkAnim") ~= nil or m:GetAttribute("IdleAnim") ~= nil) then
						table.insert(bad, name .. " sets WalkAnim/IdleAnim on an R15 rig")
					end
				end)
				t.assert(#bad == 0, table.concat(bad, "; "))
			end,
		},
		{
			name = "the interns are 2.35 studs tall and stand on their own legs",
			timeout = 40,
			run = function(t)
				local _, folder = installed(t)
				local lines = {}
				for _, name in ipairs({ "INT_Intern", "INT_Intern_2", "INT_Intern_3" }) do
					local tpl = folder:FindFirstChild(name)
					t.assert(tpl, name .. " is missing")
					-- measured as players see them: a clone in the Workspace. In
					-- ServerStorage the joints never take their pose, and all three
					-- read 2.35 there while standing 1.41 / 3.30 / 3.27 on the floor.
					local m = tpl:Clone()
					local r0 = m:FindFirstChild("HumanoidRootPart")
					if r0 then r0.Anchored = true end
					m:PivotTo(CFrame.new(0, 900, 0))
					m.Parent = workspace
					t.cleanup(function() m:Destroy() end)
					task.wait()
					local h = bodyHeight(m)
					table.insert(lines, ("%s %.3f"):format(name, h))
					t.near(h, 2.35, 0.1, name .. " head-top-to-soles height")
					local hum = m:FindFirstChildOfClass("Humanoid")
					local root = m:FindFirstChild("HumanoidRootPart")
					local lo = math.huge
					for _, f in ipairs({ "LeftFoot", "RightFoot" }) do
						local p = m:FindFirstChild(f)
						if p then
							local a = yRange(p)
							lo = math.min(lo, a)
						end
					end
					t.assert(hum and root and lo < math.huge, name .. " has no humanoid / root / feet")
					local legs = (root.Position.Y - root.Size.Y / 2) - lo
					t.near(hum.HipHeight, legs, 0.1, name .. " HipHeight vs root-bottom-above-soles")
				end
				t.log(table.concat(lines, "; "))
			end,
		},
		{
			name = "the pitchman comes dressed, holding nothing, with the joints the pen needs",
			timeout = 40,
			run = function(t)
				local _, folder = installed(t)
				local m = folder:FindFirstChild("NPC_Pitchman")
				t.assert(m, "NPC_Pitchman is missing")
				t.assert(m:FindFirstChild("RightHand"), "no RightHand to weld the pen to")
				local arm = m:FindFirstChild("RightUpperArm")
				local joint = arm and arm:FindFirstChild("RightShoulder")
				-- catalog rigs use the new avatar joints (AnimationConstraint); Interactables' raiseArm handles both
				t.assert(joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")), "no RightUpperArm.RightShoulder joint to raise")
				t.assert(m:FindFirstChildOfClass("Tool") == nil, "he is holding a Tool")
				t.assert(m:FindFirstChild("PEN_Pen", true) == nil, "he brought his own pen")
				t.assert(m:FindFirstChildOfClass("Shirt"), "no pinstripe shirt")
			end,
		},
		{
			name = "the hype men carry a sign that says what it is told",
			timeout = 40,
			run = function(t)
				local F, folder = installed(t)
				local m = folder:FindFirstChild("NPC_HypeMan")
				t.assert(m, "NPC_HypeMan is missing")
				local board = m:FindFirstChild("HYP_SignBoard", true)
				t.assert(board, "no HYP_SignBoard")
				t.eq(board:GetAttribute("SignText"), "BUY BUY BUY", "default SignText")
				-- since 2026-09-30 the sign is the Blender placard (HSG_HypeSign):
				-- the words are geometry, so there is nothing for setSign to retext.
				-- What matters is that it is there, welded, and over his head.
				if m:GetAttribute("SignMesh") then
					t.assert(m:FindFirstChild("HSG_Letters", true), "the mesh sign has no letters")
					-- measured on a clone standing in the world: in ServerStorage the
					-- rig's AnimationConstraint joints never settle, and the stored
					-- template's head floats ~4 studs above its torso
					local live = m:Clone()
					live:PivotTo(CFrame.new(0, 300, 0))
					for _, d in ipairs(live:GetDescendants()) do
						if d:IsA("BasePart") then d.Anchored = (d.Name == "HumanoidRootPart") end
					end
					live.Parent = workspace
					t.cleanup(function() live:Destroy() end)
					t.wait(0.6)
					m = live
					board = live:FindFirstChild("HYP_SignBoard", true)
					local head = m:FindFirstChild("Head")
					-- world extents: an imported MeshPart carries a baked -90 deg X
					-- rotation, so its Size.Y is its depth, not its height
					local function yRange(part)
						local h = part.Size / 2
						local cf = part.CFrame
						local ey = math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z
						return part.Position.Y - ey, part.Position.Y + ey
					end
					local boardBottom = yRange(board)
					local _, headTop = yRange(head)
					t.log(("board bottom %.2f, head top %.2f"):format(boardBottom, headTop))
					t.assert(boardBottom >= headTop - 0.1, "the sign is in front of his face")
					for _, d in ipairs(m:FindFirstChild("HYP_Sign"):GetDescendants()) do
						if d:IsA("BasePart") then
							t.assert(d:FindFirstChildOfClass("Weld"), d.Name .. " is not welded")
						end
					end
					return
				end
				local c = m:Clone()
				t.cleanup(function() c:Destroy() end)
				F.setSign(c, "SELL SELL SELL")
				local labels = 0
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("TextLabel") and d.Name == "HYP_SignText" then
						labels += 1
						t.eq(d.Text, "SELL SELL SELL", "sign label after setSign")
					end
				end
				t.eq(labels, 2, "sign faces (front and back)")
				t.eq(c:GetAttribute("SignText"), "SELL SELL SELL", "model SignText after setSign")
			end,
		},
		{
			name = "costume() describes every kind",
			run = function(t)
				local F = factory(t)
				t.assert(#F.COSTUME_KINDS >= 13, "fewer than 13 costume kinds")
				local lines = {}
				for _, kind in ipairs(F.COSTUME_KINDS) do
					local c = F.costume(kind)
					t.assert(c, "costume(" .. kind .. ") is nil")
					local parts = 0
					for _ in pairs(c.bodyParts) do parts += 1 end
					-- SHRUNK / BIG_HEAD are scale-only (Pranks)
					for _ in pairs(c.scale or {}) do parts += 1 end
					-- OCT6 F6: a classic shirt / trousers swap (THE PYJAMAS) is content too
					if c.shirt then parts += 1 end
					if c.pants then parts += 1 end
					t.assert(#c.accessories + parts > 0, kind .. " has nothing in it")
					for _, e in ipairs(c.accessories) do
						t.assert(typeof(e.AccessoryType) == "EnumItem" and type(e.AssetId) == "number",
							kind .. " has a malformed entry")
						if e.IsLayered then t.assert(type(e.Order) == "number", kind .. " layered entry has no Order") end
					end
					table.insert(lines, ("%s %d+%d"):format(kind, #c.accessories, parts))
				end
				t.assert(F.costume("NOT_A_COSTUME") == nil, "an unknown kind returned something")
				t.assert(F.costume("HEART_BOXERS").stripPants, "HEART_BOXERS keeps the trousers on")
				t.assert(F.costume("POOP_UNDIES").stripPants, "POOP_UNDIES keeps the trousers on")
				t.eq(F.costume("MEME_HEAD").bodyParts.Head, 14641417577, "MEME_HEAD head id")
				t.eq(F.costume("GOBLIN").bodyParts.Torso, 118913483275755, "GOBLIN torso id")
				t.log(table.concat(lines, " "))
			end,
		},
		{
			name = "applyCostume adds each costume and the restore puts the original back",
			slow = true,
			timeout = 150,
			run = function(t)
				local F = factory(t)
				local m, hum = probe(t)
				local base = accessories(m)
				t.assert(m:FindFirstChild("BS_ProbeExtra"), "the probe's extra accessory did not attach")
				local baseHead = hum:GetAppliedDescription().Head
				local lines = {}
				for _, kind in ipairs(F.COSTUME_KINDS) do
					local c = F.costume(kind)
					local restore = F.applyCostume(hum, kind)
					t.assert(restore, "applyCostume(" .. kind .. ") returned nil")
					local worn = accessories(m)
					local head = hum:GetAppliedDescription().Head
					local ok = restore()
					local back = accessories(m)
					local headBack = hum:GetAppliedDescription().Head
					table.insert(lines, ("%s %d>%d>%d"):format(kind, base, worn, back))
					t.assert(ok, kind .. ": the restore reported failure")
					if #c.accessories > 0 then
						-- The probe wears no layered trousers, so a strip removes
						-- nothing it counts. One less is allowed: ApplyDescription
						-- may take off the accessory it does not know about
						-- (BS_ProbeExtra), which is exactly what the restore re-adds.
						local want = base + #c.accessories
						if c.stripHeadwear or c.stripLayered then
							-- a stripHeadwear costume (and the bat suit) takes the
							-- probe's own hats / layered tops off first, by design
							t.assert(worn >= #c.accessories and worn <= want,
								("%s: %d accessories while worn, expected %d..%d"):format(kind, worn, #c.accessories, want))
						else
							t.assert(worn == want or worn == want - 1,
								("%s: %d accessories while worn, expected %d"):format(kind, worn, want))
						end
					end
					if c.bodyParts.Head then
						t.eq(head, c.bodyParts.Head, kind .. ": head while worn")
					end
					t.eq(back, base, kind .. ": accessory count after restore")
					t.eq(headBack, baseHead, kind .. ": head after restore")
					t.assert(m:FindFirstChild("BS_ProbeExtra"), kind .. ": the restore lost the non-description accessory")
				end
				t.log(table.concat(lines, "; "))
			end,
		},
		{
			name = "the contact sheet stands everyone up, labelled",
			slow = true,
			timeout = 120,
			run = function(t)
				local F = factory(t)
				t.assert(DEV, "no Server.Dev")
				local src = DEV:FindFirstChild("NpcContactSheet")
				t.assert(src and src:IsA("ModuleScript"), "Server.Dev.NpcContactSheet is missing")
				local c = src:Clone()
				c.Name = "_loading_NpcContactSheet"
				c.Parent = DEV
				local ok, Sheet = pcall(require, c)
				c:Destroy()
				t.assert(ok and type(Sheet) == "table", "NpcContactSheet failed to load: " .. tostring(Sheet))
				local had = Sheet.get() ~= nil
				local folder = Sheet.build(CFrame.new(600, 480, 600))
				if not had then
					t.cleanup(function() Sheet.teardown() end)
				end
				t.assert(folder and folder.Parent == Workspace, "build() did not return a folder in Workspace")
				local want = #F.names() + #F.COSTUME_KINDS + 1   -- +1 the approved COP_Officer beside SET_Officer
				t.log(("placed %s of %d; missing: %s"):format(tostring(folder:GetAttribute("Items")), want,
					tostring(folder:GetAttribute("Missing"))))
				t.eq(folder:GetAttribute("Items"), want, "items on the sheet")
				local small, labels = {}, 0
				for _, g in ipairs(folder:GetDescendants()) do
					-- sheet LABELS only: a SurfaceGui on a prop (the hype men's placards)
					-- is world-space art sized by the board, not a screen label
					if g:IsA("TextLabel") and not g:FindFirstAncestorWhichIsA("SurfaceGui") then
						labels += 1
						if g.TextSize < 16 then table.insert(small, g:GetFullName()) end
						if g.Text == "" then table.insert(small, g:GetFullName() .. " (empty)") end
					end
				end
				t.assert(labels >= want * 2, "fewer labels than items")
				t.assert(#small == 0, "labels under 16 px or empty: " .. table.concat(small, ", "))
				local models = Sheet.models()
				t.assert(#models >= #F.names(), "models() (the PreviewRoom contract) lists fewer than the cast")
			end,
		},
	},
}
