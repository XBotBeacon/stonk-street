--!strict
--[[
	MoneyMoments (client, floor) — M1 (2026-10-05). Wiring only; the pixels
	are UI/MoneyCard, UI/DeskShop and UI/MachinePanel, the rules are the
	server's (Services/MoneyMoments).

	  THE BELL        a ProximityPrompt on the bell stand's plinth (the
	                  stand is built by the server at boot), RING THE BELL ·
	                  <live price> R$ -> PromptProductPurchase(PROD_BELL).
	                  2026-10-11: ALWAYS there. Not on sale (id 0 today)
	                  it reads THE BELL · SOON and says so in a toast; in
	                  Studio it rings for free through the dev panel's own
	                  RING THE BELL (FREE) (money.bell -> Purchases:devGrant,
	                  the real delivery), so the ring can be tested.
	  FOR THE FLOOR   the DeskShop's third section in the SHOP phase: A ROUND
	                  FOR THE FLOOR, MAKE IT RAIN, THE BAND (Robux, never the
	                  Bank). Shown when any is on sale, and always in Studio.
	  THE LEAVING DO  at the CASHOUT party, one card: A ROUND FOR THE FLOOR.
	  THE FIRST-PURCHASE CARD   PurchaseUpdate { kind = "offer" } from the
	                  server, once per player ever: THE SIGNING BONUS.
	  THE QUEUE       PurchaseUpdate { kind = "queued", text } -> one toast.

	Prices are read live (shared/RobuxPrice), so regional pricing shows the
	price the prompt will ask for. A floor-wide moment is not offered while
	the floor's queue is full (Workspace attribute BSMomentQueue).
	No new remote: PurchaseUpdate, PhaseChanged and the prompts.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PlaceRole = require(Shared:WaitForChild("PlaceRole"))
-- PRELIVE (2026-10-22): was `isGame()`, so Studio (MENU role) never ran this; and
-- it waits for a live MENU's local fallback run (PlaceRole.waitForFloor)
PlaceRole.waitForFloor()

local Remotes = require(Shared:WaitForChild("Remotes"))
local RobuxPrice = require(Shared:WaitForChild("RobuxPrice"))
local UI = script.Parent:WaitForChild("UI")
local MoneyCard = require(UI:WaitForChild("MoneyCard"))

local player = Players.LocalPlayer
local MM = (Config :: any).MONEY_MOMENTS or {}
local IS_STUDIO = RunService:IsStudio()

local card = MoneyCard.new(player:WaitForChild("PlayerGui"))

local function priceOf(row: any): string
	return RobuxPrice.text(row)
end

local function queueFull(): boolean
	return (tonumber(workspace:GetAttribute("BSMomentQueue")) or 0) >= (tonumber(MM.QUEUE_MAX) or 8)
end

local function isMoment(sku: string): boolean
	return sku == "PROD_RAIN" or sku == "PROD_BAND" or sku == "PROD_BELL"
end

-- One door for every Robux button on the floor that is not the machine's.
local function buy(sku: string)
	local row = Config.robuxBySku(sku)
	if not row or not Config.robuxOnSale(row) then
		card:toast("Not on sale yet.")
		return
	end
	if isMoment(sku) and queueFull() then
		card:toast("The floor is booked. Try again in a minute.")
		return
	end
	local ok = pcall(function()
		if row.kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, tonumber(row.id) :: number)
		else
			MarketplaceService:PromptProductPurchase(player, tonumber(row.id) :: number)
		end
	end)
	if not ok then card:toast("The purchase prompt could not be opened.") end
end

-- ── THE BELL ────────────────────────────────────────────────────────
-- 2026-10-11, the owner: "I don't even know what it's there for, nothing
-- happens, there's no option to ring it". The prompt used to exist only
-- while PROD_BELL was on sale, and it never has been, so the bell had no
-- prompt at all. Now it always has one; what pressing it does depends on
-- whether the product is live.
local bellRow = Config.robuxBySku("PROD_BELL")
local function bellOnSale(): boolean
	return bellRow ~= nil and Config.robuxOnSale(bellRow)
end

-- Studio only: the dev panel's RING THE BELL (FREE), the real delivery with
-- no receipt (MoneyMoments:registerDevActions, id money.bell). The server
-- re-checks Studio and the dev allow-list; this is only the door to it.
local function devRing()
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.fn("DevRequest"):InvokeServer({ op = "run", id = "money.bell" })
		end)
		if not ok or typeof(res) ~= "table" or res.ok ~= true then
			card:toast("Studio: the free ring was refused" ..
				(if ok and typeof(res) == "table" and res.message then (": " .. tostring(res.message)) else "."))
		end
	end)
end

local function attachBell(stand: Instance)
	if not stand:IsA("Model") then return end
	local partName = stand:GetAttribute("BSBellPrompt")
	if typeof(partName) ~= "string" then return end
	local anchor = stand:WaitForChild(partName, 10)
	if not anchor or anchor:FindFirstChild("BS_BellPrompt") then return end
	local p = Instance.new("ProximityPrompt")
	p.Name = "BS_BellPrompt"
	p.ActionText = "RING THE BELL"
	p.ObjectText = if bellOnSale() then ("THE BELL · %s R$"):format(priceOf(bellRow :: any))
		elseif IS_STUDIO then "THE BELL · STUDIO: FREE"
		else "THE BELL · SOON"
	p.KeyboardKeyCode = Enum.KeyCode.F
	p.GamepadKeyCode = Enum.KeyCode.ButtonY
	p.MaxActivationDistance = 9
	p.HoldDuration = 0
	p.RequiresLineOfSight = false
	p.Parent = anchor
	p.Triggered:Connect(function()
		if bellOnSale() then
			buy("PROD_BELL")
		elseif IS_STUDIO then
			devRing()
		else
			card:toast(tostring((MM.BELL or {}).SOON_TEXT or "Not on sale yet."))
		end
	end)
	RobuxPrice.onChanged(function(sku, price)
		if sku == "PROD_BELL" and p.Parent and bellOnSale() then p.ObjectText = ("THE BELL · %d R$"):format(price) end
	end)
end

task.spawn(function()
	local name = tostring((MM.BELL or {}).NAME or "BEL_BellStand")
	local found = workspace:FindFirstChild(name, true)
	if found then attachBell(found) end
	workspace.DescendantAdded:Connect(function(d)
		if d.Name == name then task.defer(attachBell, d) end
	end)
end)

-- ── FOR THE FLOOR: the desk shop's third section ─────────────────────
local floorRows = {}
local anyOnSale = false
for _, sku in ipairs({ "PROD_ROUND", "PROD_RAIN", "PROD_BAND" }) do
	local r = Config.robuxBySku(sku)
	if r then
		table.insert(floorRows, r)
		if Config.robuxOnSale(r) then anyOnSale = true end
	end
end

local deskShop: any = nil
if anyOnSale or IS_STUDIO then
	task.spawn(function()
		local okD, DeskShop = pcall(function() return require(UI:WaitForChild("DeskShop", 10) :: ModuleScript) end)
		if not okD or not DeskShop then return end
		local t0 = os.clock()
		while not (DeskShop :: any).get() and os.clock() - t0 < 30 do task.wait(0.5) end
		local ds = (DeskShop :: any).get()
		if not ds or not ds.addRobuxSection then return end
		ds:addRobuxSection(floorRows, priceOf, buy)
		deskShop = ds
	end)
end

local function repaintDeskShop()
	if deskShop and deskShop.paintRobux then
		pcall(function() deskShop:paintRobux(priceOf, queueFull()) end)
	end
end
workspace:GetAttributeChangedSignal("BSMomentQueue"):Connect(repaintDeskShop)
RobuxPrice.onChanged(function() repaintDeskShop() end)

-- ── THE LEAVING DO: a round, at the party ────────────────────────────
local roundRow = Config.robuxBySku("PROD_ROUND")
local prevPhase: string? = nil
Remotes.get("PhaseChanged").OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	local phase = p.phase
	if phase == prevPhase then return end
	prevPhase = phase
	if phase == Config.PHASE.SHOP then
		repaintDeskShop()
	elseif phase == Config.PHASE.CASHOUT and roundRow and (Config.robuxOnSale(roundRow) or IS_STUDIO) then
		-- after the CASHOUT card has had its moment
		task.delay(5, function()
			if prevPhase ~= Config.PHASE.CASHOUT or card:isShowing() then return end
			card:show({
				kicker = "THE LEAVING DO",
				line = "There is a cake. Somebody should buy a round.",
				row = roundRow, price = priceOf(roundRow), onBuy = buy,
			})
		end)
	elseif card:isShowing("PROD_ROUND") then
		card:hide()
	end
end)

-- ── the server's messages ─────────────────────────────────────────────
Remotes.get("PurchaseUpdate").OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	if p.kind == "offer" then
		local row = Config.robuxBySku(tostring(p.sku))
		if not row then return end
		card:show({
			kicker = tostring(p.kicker or ""),
			line = tostring(p.line or ""),
			row = row, price = priceOf(row), onBuy = buy,
			-- the dev panel sends it with the id still 0: show it as it will look
			state = if p.dev == true and not Config.robuxOnSale(row) then "SOON" else nil,
		})
	elseif p.kind == "queued" and typeof(p.text) == "string" then
		card:toast(p.text, 5)
	elseif p.kind == "granted" then
		if card:isShowing(tostring(p.sku)) then card:hide() end
		repaintDeskShop()
	end
end)
