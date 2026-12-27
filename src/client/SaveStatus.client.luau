--!strict
--[[
	SaveStatus — LIVE BUG 2026-10-11 (docs/LIVE_BUG_2026-10-11.md).

	What the owner saw: the menu opened with NO data ($0, an empty CAREER
	pill, a blank LOGIN STREAK, TODAY'S THREE with no text) and ~30 s later
	Roblox's "kicked by this experience" box. The server was waiting out a
	session lock the whole time and nothing on screen said so: MenuController
	reveals the menu after 6 s whether or not a profile has arrived.

	This script is the honest version of that wait. Services/Save sets the
	Player attribute BS_SaveState:
	    loading   reading the store
	    waiting   another server still holds the save; waiting for it to let go
	    ready / readonly / memory   loaded (nothing to show)
	    failed    could not be read: blank, UNSAVED session (Save retries behind)

	  MENU role   loading / waiting: a centred card over a dim scrim, ABOVE
	              the menu (DisplayOrder 150 > the menu's 90; under the
	              tutorial's 200 and the loading screen's 10000), so the empty
	              menu cannot be pressed. Shown after a 1 s grace so a normal
	              fast load never flashes it. The wait shows its clock.
	              failed: a slim strip at the top that stays until the save
	              comes back (Save:_recover) or the player leaves.
	  GAME role   no card (a run may be under way): the strip only, for
	              waiting and failed.

	Sizes are Scale with a text-size cap (the owner's UI rule: scale, not
	offset). Purely a readout: it fires nothing and decides nothing.
	MenuController reads the same attribute to hold the menu back.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceRole = require(Shared:WaitForChild("PlaceRole"))
local Theme = require(script.Parent:WaitForChild("UI"):WaitForChild("Theme"))
-- 2026-10-11 (night verify): the phone layout; on 844x390 the desktop card
-- was 249x78 and drew the body at ~9 px and the strip at ~8 px
local Screen = require(script.Parent:WaitForChild("UI"):WaitForChild("Screen"))
-- MOBILE HUD (2026-10-14): in a run on a phone the strip is a message in the phone
local HudQueue = require(script.Parent:WaitForChild("UI"):WaitForChild("HudQueue"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ATTR = "BS_SaveState"
local GRACE = 1.0
local isMenu = PlaceRole.isMenu()

local COPY = {
	loading = {
		title = "LOADING YOUR SAVE",
		body = "Fetching your Cash, career and streak.",
	},
	waiting = {
		title = "YOUR LAST SESSION IS STILL CLOSING",
		body = "Another server is finishing your save. You are in as soon as it lets go. Nothing is lost.",
	},
	failed = {
		title = "YOUR SAVE COULD NOT BE LOADED",
		body = "This session is not being saved. Trying again in the background; rejoin if it does not come back.",
	},
}

-- ── the card (menu: loading / waiting) ───────────────────────────────
local gui = Theme.screenGui("BS_SaveStatus", 150)
gui.Enabled = false
gui.Parent = playerGui

local scrim = Theme.scrim(gui, 0.35)
scrim.Active = true -- swallow clicks meant for the empty menu underneath

local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromScale(0.42, 0.2)
card.BackgroundColor3 = Theme.C.PANEL
card.BorderSizePixel = 0
card.ZIndex = 2
card.Parent = gui
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Theme.RADIUS)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.C.EDGE
	stroke.Thickness = 1
	stroke.Parent = card
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.Name = "Ratio"
	ratio.AspectRatio = 3.2
	ratio.Parent = card
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(280, 0)
	size.Parent = card
end

local title = Theme.text(card, "label", "", Theme.C.INK)
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.fromScale(0.5, 0.14)
title.Size = UDim2.fromScale(0.88, 0.22)
title.ZIndex = 3
Theme.maxSize(title, 26, 12)

local body = Theme.text(card, "body", "", Theme.C.DIM)
body.AnchorPoint = Vector2.new(0.5, 0)
body.Position = UDim2.fromScale(0.5, 0.42)
body.Size = UDim2.fromScale(0.88, 0.26)
body.TextWrapped = true
body.TextScaled = true -- after TextWrapped (Theme.text's ordering note)
body.ZIndex = 3
Theme.maxSize(body, 17, 10)

local clock = Theme.num(card, "", Theme.C.DIM)
clock.AnchorPoint = Vector2.new(0.5, 0)
clock.Position = UDim2.fromScale(0.5, 0.74)
clock.Size = UDim2.fromScale(0.5, 0.14)
clock.ZIndex = 3
Theme.maxSize(clock, 15, 10)

-- ── the strip (failed anywhere; waiting in the GAME place) ────────────
local stripGui = Theme.screenGui("BS_SaveStatusStrip", 160)
stripGui.Enabled = false
stripGui.Parent = playerGui

local strip = Instance.new("Frame")
strip.Name = "Strip"
strip.AnchorPoint = Vector2.new(0.5, 0)
strip.Position = UDim2.fromScale(0.5, 0.07)
strip.Size = UDim2.fromScale(0.5, 0.06)
strip.BackgroundColor3 = Theme.C.PANEL
strip.BackgroundTransparency = 0.08
strip.BorderSizePixel = 0
strip.Parent = stripGui
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Theme.RADIUS)
	corner.Parent = strip
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.C.WARN or Theme.C.EDGE
	stroke.Thickness = 1
	stroke.Parent = strip
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(300, 34)
	size.Parent = strip
end

local stripText = Theme.text(strip, "body", "", Theme.C.INK)
stripText.AnchorPoint = Vector2.new(0.5, 0.5)
stripText.Position = UDim2.fromScale(0.5, 0.5)
stripText.Size = UDim2.fromScale(0.94, 0.8)
stripText.TextWrapped = true
stripText.TextScaled = true
Theme.maxSize(stripText, 15, 10)

-- 2026-10-11 (night verify): a landscape phone (Screen.isCompact) gets a
-- taller card and a bigger strip, below Roblox's top strip, so the body
-- reads at ~13-15 real px instead of ~8-9. Desktop is unchanged.
local function layout()
	local compact = Screen.isCompact(gui)
	local ratio = card:FindFirstChild("Ratio") :: UIAspectRatioConstraint?
	if compact then
		card.Size = UDim2.fromScale(0.5, 0.38)
		if ratio then ratio.AspectRatio = 2.4 end
		strip.Position = UDim2.fromScale(0.5, 0.17)
		strip.Size = UDim2.fromScale(0.62, 0.15)
	else
		card.Size = UDim2.fromScale(0.42, 0.2)
		if ratio then ratio.AspectRatio = 3.2 end
		strip.Position = UDim2.fromScale(0.5, 0.07)
		strip.Size = UDim2.fromScale(0.5, 0.06)
	end
end
layout()
Screen.onChanged(gui, layout)

-- ── state ─────────────────────────────────────────────────────────────
local shownState: string? = nil
local postedState: string? = nil -- MOBILE HUD (2026-10-14): the state last sent to the phone
local stateSince = os.clock()
local waitSince: number? = nil
local token = 0

local function render()
	local state = player:GetAttribute(ATTR)
	local s = if typeof(state) == "string" then state else nil
	local wantCard = isMenu and (s == "loading" or s == "waiting")
	local wantStrip = s == "failed" or (not isMenu and s == "waiting")

	if wantCard then
		local c = COPY[s :: string]
		title.Text = c.title
		body.Text = c.body
	end
	-- a lock wait shows at once (it is never the fast path); a plain load
	-- only after the grace
	gui.Enabled = wantCard and (s == "waiting" or (os.clock() - stateSince) >= GRACE)
	if wantStrip then
		local c = COPY[s :: string]
		stripText.Text = c.title .. "  ·  " .. c.body
	end
	--[[
		MOBILE HUD (2026-10-14): in a run (the GAME place) on a phone the
		save status is not a strip across the top: it is one message in the
		phone, with the badge, once per state. The menu's card and strip are
		unchanged (no run is under way there, and no phone exists).
	]]
	if wantStrip and not isMenu and HudQueue.active() and HudQueue.phone() then
		if postedState ~= s then
			postedState = s
			local c = COPY[s :: string]
			HudQueue.flavour({ from = "IT DESK", text = c.title .. ". " .. c.body })
		end
		wantStrip = false
	elseif not wantStrip then
		postedState = nil
	end
	stripGui.Enabled = wantStrip
	shownState = s
end

player:GetAttributeChangedSignal(ATTR):Connect(function()
	local s = player:GetAttribute(ATTR)
	if s == "waiting" then
		waitSince = waitSince or os.clock()
	elseif s ~= "loading" then
		waitSince = nil
	end
	-- the grace runs from the first "busy" state, not from each change
	if not (shownState == "loading" or shownState == "waiting") then
		stateSince = os.clock()
	end
	token += 1
	local mine = token
	render()
	task.delay(GRACE + 0.05, function()
		if token == mine then render() end
	end)
end)

-- the wait's clock, and the grace for a state that was set before this ran
RunService.Heartbeat:Connect(function()
	if not gui.Enabled then
		local s = player:GetAttribute(ATTR)
		if isMenu and (s == "loading" or s == "waiting") and (os.clock() - stateSince) >= GRACE then
			render()
		end
		return
	end
	if waitSince then
		local t = math.floor(os.clock() - waitSince)
		clock.Text = ("WAITING %d:%02d"):format(t // 60, t % 60)
	else
		clock.Text = ""
	end
end)

render()
