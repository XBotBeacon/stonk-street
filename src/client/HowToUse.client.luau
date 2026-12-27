--!strict
--[[
	HowToUse (client) — OCT6 F5 (2026-10-06). Who shows the HOW TO USE card.

	  PurchaseUpdate { kind = "granted", sku }   a pass (or the snack) just
	      landed — a real purchase or a Studio dev grant. The card says where
	      it is (Config.HOW_TO_USE, through shared/HowToUse). Floor products
	      without steps get no card: the moment itself is the receipt.
	  PurchaseUpdate { kind = "reserved" }       Services/Passes stood this
	      player up from THE CORNER DESK. The card says whose desk it is and
	      closes itself.

	Cash items bought in the menu shop: MenuController shows the card itself
	(the buy is a PartyQuery reply, not a push).

	MENU role: the card's MY WARDROBE button opens the shop's wardrobe view
	(Menu.get():openWardrobe), only while the menu is up. GAME role: no
	button; the steps say where to go.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local PlaceRole = require(Shared:WaitForChild("PlaceRole"))

local UI = script.Parent:WaitForChild("UI")
local HowToCard = require(UI:WaitForChild("HowToCard"))

local HTU: any = (Config :: any).HOW_TO_USE or {}
local player = Players.LocalPlayer
local card = HowToCard.get(player:WaitForChild("PlayerGui"))

if PlaceRole.isMenu() then
	local Menu = require(UI:WaitForChild("Menu"))
	card.canAct = function(action: string): boolean
		local m = Menu.get()
		return action == "WARDROBE" and m ~= nil and m.gui ~= nil and m.gui.Enabled == true
	end
	card.onAction = function(action: string)
		local m = Menu.get()
		if action == "WARDROBE" and m and m.gui and m.gui.Enabled then
			m:openWardrobe(true)
		end
	end
end

Remotes.get("PurchaseUpdate").OnClientEvent:Connect(function(p)
	if typeof(p) ~= "table" then return end
	if p.kind == "granted" and typeof(p.sku) == "string" then
		-- a moment's own banner / the machine's line already said it
		card:showFor(p.sku)
	elseif p.kind == "reserved" then
		card:show({
			kicker = tostring(HTU.RESERVED_KICKER or "RESERVED"),
			title = "THE CORNER DESK",
			steps = { tostring(HTU.RESERVED_LINE or "") },
			seconds = 6,
		})
	end
end)
