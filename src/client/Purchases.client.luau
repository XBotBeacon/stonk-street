--!strict
--[[
	Purchases (client, floor) — the vending machine.

	2026-10-11, the owner: "vending machines doesn't have a menu to buy
	things yet". It had two prompts: BUY A SNACK (E, a random block out of
	the flap) and PAY WITH ROBUX (F, built only while a product was on
	sale, so never). Now every machine has ONE prompt, BROWSE (E, copy and
	reach from InteractDefs.PROMPTS.VENDING; Interact.client no longer
	builds one), which opens UI/VendingPanel: the free snacks and the Robux
	snack, with pictures. Built whether or not anything is on sale.

	  FREE    press one -> InteractRequest { kind = VENDING, slot, act = id }:
	          the server's own path (_vend: reach, the 1.5 s cooldown, the
	          snack cap), which drops that snack's model out of the flap.
	          The panel closes so you see it fall.
	  ROBUX   press a key -> PurchaseQuery { action = "snack", id } so the
	          server knows which one -> press the price ->
	          MarketplaceService:PromptProductPurchase(PROD_SNACK). Granted on
	          the server (Services/Purchases.luau); PurchaseUpdate says when.
	          Not on sale: NOT YET. In Studio: the dev panel's own
	          data.devSnack (Purchases:devGrant, the real delivery, free).

	The panel closes itself when you walk Config.VENDING_WALK_AWAY studs
	from the machine. A Round For The Floor is no longer sold here; the
	desk shop's FOR THE FLOOR section sells it (MoneyMoments.client).
	UI/MachinePanel (the old Robux-only panel) is no longer used.
]]

local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local PlaceRole = require(Shared.PlaceRole)
local Defs = require(Shared.InteractDefs)

-- (2026-10-21): was `isGame()`, so BROWSE never existed in a Studio playtest
-- (Studio is the MENU place running the day locally) and its live clash with
-- TAKE A JELLY was never seen. The same gate as OfficeGames.client.
PlaceRole.waitForFloor() -- PRELIVE (2026-10-22): also wakes for a live MENU's local run

-- 2026-10-04: a Robux purchase going through (product or pass) has its sound
-- (Config.SOUND_USE.PURCHASE_OK), for a pass bought while no product is
-- on sale too.
do
	local okB, SoundBank = pcall(function() return require(Shared:WaitForChild("SoundBank", 5) :: ModuleScript) end)
	if okB and SoundBank then
		Remotes.get("PurchaseUpdate").OnClientEvent:Connect(function(p)
			if typeof(p) == "table" and p.kind == "granted" then
				pcall((SoundBank :: any).playUse, "PURCHASE_OK")
			end
		end)
	end
end

local VendingPanel = require(script.Parent:WaitForChild("UI"):WaitForChild("VendingPanel"))

local player = Players.LocalPlayer
local PurchaseQuery = Remotes.fn("PurchaseQuery")
local PurchaseUpdate = Remotes.get("PurchaseUpdate")
local InteractRequest = Remotes.get("InteractRequest")
local IS_STUDIO = RunService:IsStudio()

local panel = VendingPanel.new(player:WaitForChild("PlayerGui"))

-- the machine whose prompt opened the panel
type Machine = { inst: Instance, anchor: BasePart, slot: number, prompt: ProximityPrompt }
local at: Machine? = nil

local function sendChoice(id: string?)
	if not id then return end
	pcall(function()
		PurchaseQuery:InvokeServer({ action = "snack", id = id })
	end)
end

local lastFree = 0
panel.onFree = function(id: string)
	local m = at
	if not m then return end
	-- the server's cooldown is the rule; this only stops a double click
	-- from looking like nothing happened
	local now = os.clock()
	if now - lastFree < (tonumber(Defs.COOLDOWN[Defs.ID.VENDING]) or 1.5) then
		panel:say("One at a time. It is still falling.", "warn")
		return
	end
	-- (2026-10-21): belt and braces. The panel closes at VENDING_WALK_AWAY
	-- (14, from the keypad); the server vends within 9 + REACH_SLACK of the
	-- machine's centre. If those ever drift apart a press must say why
	-- instead of doing nothing.
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local centre = if m.inst:IsA("Model") then (m.inst :: Model):GetBoundingBox().Position
			elseif m.inst:IsA("BasePart") then (m.inst :: BasePart).Position else m.anchor.Position
		local reach = (tonumber(Defs.PROMPTS[Defs.ID.VENDING].dist) or 9) + (tonumber(Defs.REACH_SLACK) or 0)
		if (root.Position - centre).Magnitude > reach then
			panel:say("Step closer to the machine.", "warn")
			lastFree = 0
			return
		end
	end
	lastFree = now
	InteractRequest:FireServer({ kind = Defs.ID.VENDING, slot = m.slot, act = id })
	panel:setOpen(false)
end

panel.onPick = function(id: string)
	task.spawn(sendChoice, id)
end

panel.onBuy = function(sku: string)
	local row = Config.robuxBySku(sku)
	if not row or row.kind ~= "product" then return end
	if not Config.robuxOnSale(row) then
		if IS_STUDIO then
			-- Studio: the dev panel's free grant of the snack you pressed
			panel:say("Studio: granting it for free.")
			task.spawn(function()
				sendChoice(panel.chosen)
				local ok, res = pcall(function()
					return Remotes.fn("DevRequest"):InvokeServer({ op = "run", id = "data.devSnack" })
				end)
				if not ok or typeof(res) ~= "table" or res.ok ~= true then
					panel:say("Studio: the free grant was refused.", "warn")
				end
			end)
			return
		end
		panel:say("Not on sale yet.", "warn")
		return
	end
	-- the snack choice has to reach the server before the receipt does
	sendChoice(panel.chosen)
	panel:say("Opening the purchase prompt.")
	local ok = pcall(function()
		MarketplaceService:PromptProductPurchase(player, tonumber(row.id) :: number)
	end)
	if not ok then panel:say("The purchase prompt could not be opened.", "warn") end
end

panel.onClosed = function()
	local m = at
	if m and m.prompt.Parent then m.prompt.Enabled = m.inst:GetAttribute("BSVendDown") ~= true end
end

PurchaseUpdate.OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	if p.kind == "granted" and p.sku == "PROD_SNACK" then
		-- S4: click / tap / RT, whichever this player is holding
		local how = require(script.Parent:WaitForChild("UI"):WaitForChild("InputHints")).glyph("USE_TOOL")
		panel:say(("It is in your hand. %s to eat it."):format(
			if how == "CLICK" then "Click" elseif how == "TAP" then "Tap" else ("Press " .. how)), "good")
	elseif p.kind == "closed" and panel:isOpen() then
		panel:say("")
	end
end)

-- walking away closes it (so does a machine or a body that is gone)
RunService.Heartbeat:Connect(function()
	if not panel:isOpen() then return end
	local m = at
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not m or not m.anchor.Parent or not root
		-- OFFICE GAMES (2026-10-15): THE SHAKE. A machine on its front is not browsed.
		or m.inst:GetAttribute("BSVendDown") == true
		or (root.Position - m.anchor.Position).Magnitude > (tonumber((Config :: any).VENDING_WALK_AWAY) or 14) then
		panel:setOpen(false)
	end
end)

-- ── the one prompt on every machine ──
local function attach(inst: Instance)
	if inst:GetAttribute(Defs.ATTR_KIND) ~= Defs.ID.VENDING then return end
	local named = inst:GetAttribute(Defs.ATTR_PROMPT_PART)
	local anchor: Instance? = nil
	if typeof(named) == "string" then
		anchor = if inst:IsA("BasePart") and inst.Name == named then inst else inst:FindFirstChild(named, true)
	end
	if not anchor and inst:IsA("BasePart") then anchor = inst end
	if not anchor then anchor = inst:FindFirstChildWhichIsA("BasePart", true) end
	if not anchor or not anchor:IsA("BasePart") or anchor:FindFirstChild("BS_VendPrompt") then return end
	local part = anchor :: BasePart

	local spec = Defs.PROMPTS[Defs.ID.VENDING]
	local p = Instance.new("ProximityPrompt")
	p.Name = "BS_VendPrompt"
	p.ActionText = spec.action
	p.ObjectText = spec.object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.MaxActivationDistance = spec.dist
	p.HoldDuration = spec.hold
	p.RequiresLineOfSight = false
	-- (2026-10-21): live on her phone the machine showed only TAKE A JELLY.
	-- Both prompts hang on VM_Keypad: PromptStyle drew their rings on the
	-- same spot (JELLY on top), and on touch OnePerButton shows one prompt
	-- only. AlwaysShow + PromptStyle's stacking (BSStackOrder: BROWSE first)
	-- puts BROWSE beside TAKE A JELLY on every input.
	p.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	p:SetAttribute("BSStackOrder", 1)
	p.Parent = part
	p.Triggered:Connect(function()
		local slot = tonumber(inst:GetAttribute(Defs.ATTR_SLOT)) or 1
		at = { inst = inst, anchor = part, slot = slot, prompt = p }
		-- E would re-fire the prompt under the panel; the panel binds E to close
		p.Enabled = false
		panel:setOpen(true)
	end)
end

for _, inst in ipairs(CollectionService:GetTagged(Defs.TAG)) do attach(inst) end
CollectionService:GetInstanceAddedSignal(Defs.TAG):Connect(attach)
