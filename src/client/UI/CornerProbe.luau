--!nonstrict
--[[
	CornerProbe — CORNERS (2026-10-18). Studio only. The client half of the
	UiCorners suite (src/server/Dev/Tests/UiCorners.luau): it puts each gui in
	a state and Shared.CornerLint measures what the player would see.

	HUD.client starts it (it owns the phone, the desk shop and the HUD fakes).
	The suite makes ReplicatedStorage.BS_UiProbe and invokes it:
	    ("view",  { w, h, touch, safeX? })   emulate a screen (UI/Screen)
	    ("clear")                            back to the real screen, all shut
	    ("phone", "closed" | "open" | "aside" | "open:MARKET" ...)
	    ("fake",  "day" | "event" | "call" | "news" | "termOpen" | ...)  BS_MobileHudProbe's
	    ("shop",  bool)    the desk shop     ("bag", bool)      the hotbar's bag
	    ("vend",  bool)    the vending panel ("machine", bool)  the old machine panel (unused)
	    ("howto", key | false)               the how-to-use card
	    ("menu",  "SHOP" | ... | false)      the menu gui on, at a screen
	    ("force", { gui, name, on })         a frame shown on its own (the golf scorecard)
	    ("meter", { probe, f, bands } | { probe, off = true })   a shot meter held (2026-10-18)
	    ("tutorial", "start" | "skip")
	    ("scan",  { roots = { names }? })    CornerLint over the enabled guis
	    ("shown", { gui, name? })            what that gui / frame draws now (0 = not on screen)
	    ("bleed", { roots? })                Shared.FullBleed over the enabled guis (2026-10-21)
	    ("payday", "WON" | "LOST" | false)   the paycheck in its own gui, BS_Payday (2026-10-21)
	From the MCP the same commands work through a CLIENT execute_luau (a
	require there is a fresh copy without the HUD's objects, so go through
	the live one):
	    local f = game.Players.LocalPlayer:WaitForChild("BS_CornerProbe")
	    f:Invoke("view", { w = 844, h = 390, touch = true })  f:Invoke("phone", "closed")
	    return f:Invoke("scan").text
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CornerLint = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CornerLint"))
-- REAL DEVICE (2026-10-21): the backdrop check, the "bleed" command
local FullBleed = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FullBleed"))

local P = {}

local ctx: any = nil
local forced: { [Instance]: any } = {}
local posedBy: { [string]: { Instance } } = {} -- (2026-10-18): cmds.meter's held meters
local menuWas: boolean? = nil

local function pg(): PlayerGui
	return Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
end

local function UI(): Instance
	return script.Parent
end

local function mod(name: string): any
	local m = UI():FindFirstChild(name)
	return m and require(m :: ModuleScript)
end

local function settle(s: number?)
	task.wait(s or 0.45)
end

local cmds: { [string]: (any) -> any } = {}

function cmds.view(a)
	local lp = Players.LocalPlayer
	pg():SetAttribute("BS_EmulateViewport", Vector2.new(a.w, a.h))
	pg():SetAttribute("BS_EmulateSafeX", a.safeX)
	lp:SetAttribute("BS_ForceInput", if a.touch then "touch" else nil)
	settle(0.6)
	return true
end

function cmds.clear()
	local lp = Players.LocalPlayer
	pcall(cmds.phone, "closed")
	pcall(cmds.shop, false)
	pcall(cmds.bag, false)
	pcall(cmds.vend, false)
	pcall(cmds.machine, false)
	pcall(cmds.howto, false)
	pcall(cmds.menu, false)
	pcall(cmds.payday, false) -- (2026-10-21)
	for name in pairs(posedBy) do pcall(cmds.meter, { probe = name, off = true }) end -- (2026-10-18)
	for g in pairs(forced) do pcall(cmds.force, { inst = g, on = false }) end
	if ctx and ctx.fakes and ctx.fakes.termClose then pcall(ctx.fakes.termClose) end
	pg():SetAttribute("BS_EmulateViewport", nil)
	pg():SetAttribute("BS_EmulateSafeX", nil)
	lp:SetAttribute("BS_ForceInput", nil)
	settle(0.4)
	return true
end

function cmds.phone(state: string)
	local phone = ctx.phone
	local what, app = string.match(tostring(state), "^(%a+):?(%a*)$")
	if phone.aside and what ~= "aside" then phone:setAside(false) end
	if what == "open" then
		phone:setOpen(true, if app ~= "" then app else nil)
	elseif what == "aside" then
		phone:setOpen(false)
		phone:setAside(true)
	else
		phone:setOpen(false)
	end
	-- land the state now: a hidden Studio does not render, and a GUI tween
	-- only steps on a rendered frame (measured 10-18: RenderStepped 0/s)
	if phone.tween then phone.tween:Cancel() end
	phone:_place(nil)
	settle(0.6)
	return true
end

-- RenderStepped frames in half a second (0 = Studio is not drawing: tweens stall)
function cmds.rendering()
	local n = 0
	local c = RunService.RenderStepped:Connect(function() n += 1 end)
	task.wait(0.5)
	c:Disconnect()
	return n
end

-- FLAKES (2026-10-22): snapped tweens (shared/TweenSnap) while Studio is hidden:
-- every tween is frozen then (measured), so the tutorial's film never moves
function cmds.snap(on: boolean)
	Players.LocalPlayer:SetAttribute("BS_ProbeSnapTweens", if on then true else nil)
	return true
end

function cmds.fake(name: string)
	local f = ctx.fakes and ctx.fakes[name]
	if not f then return { error = "no fake " .. tostring(name) } end
	f()
	settle(0.8)
	return true
end

function cmds.shop(on: boolean)
	local ds = ctx.deskShop
	if ds and ds.setVisible then ds:setVisible(on == true) end
	settle()
	return true
end

function cmds.bag(on: boolean)
	local g = pg():FindFirstChild("BS_Hotbar")
	if g then g:SetAttribute("BS_ProbeBag", on == true) end
	settle()
	return g ~= nil
end

-- the vending panel; in the MENU place (Studio's) Purchases.client never
-- builds one, so the probe builds its own and throws it away on close
local madeVend: any = nil
function cmds.vend(on: boolean)
	local V = mod("VendingPanel")
	-- (2026-10-21): always the probe's own panel, BS_VendingProbe: the live
	-- one (Purchases.client builds it in Studio now) closes itself 14 studs
	-- from the machine, so it never stayed open for a measurement
	local p = madeVend
	if (not p or not p.gui.Parent) and on then
		local live = V.get and V.get()
		madeVend = V.new(pg())
		madeVend.gui.Name = "BS_VendingProbe"
		p = madeVend
		-- VendingPanel.get() stays the live panel
		if live and live ~= madeVend then pcall(function() (V :: any)._setCurrent(live) end) end
	end
	if p then p:setOpen(on == true) end
	if not on and madeVend then
		madeVend.gui:Destroy()
		madeVend = nil
	end
	settle()
	return p ~= nil
end

function cmds.machine(on: boolean)
	local M = mod("MachinePanel")
	local p = M and M.get and M.get()
	if p then p:setOpen(on == true) end
	settle()
	return p ~= nil
end

function cmds.howto(key: any)
	local H = mod("HowToCard")
	local c = H and H.get(pg())
	if not c then return false end
	if key then
		if not c:showFor(tostring(key)) then
			c:show({ kicker = "HOW TO USE", title = "PROBE", steps = { "One step.", "Two steps." } })
		end
	elseif c.hide then
		c:hide()
	end
	settle()
	return true
end

function cmds.menu(screen: any)
	local g = pg():FindFirstChild("BrokeStreetMenu")
	if not g then return false end
	if screen then
		if menuWas == nil then menuWas = (g :: ScreenGui).Enabled end
		(g :: ScreenGui).Enabled = true
		g:SetAttribute("BS_ShowScreen", tostring(screen))
		settle(0.5)
	elseif menuWas ~= nil then
		(g :: ScreenGui).Enabled = menuWas
		menuWas = nil
	end
	return true
end

-- its owner may switch a forced frame's gui back off on its own clock (the
-- golf client does, away from a hole): put the chain back on right before
-- every measurement
local function reassert()
	for inst in pairs(forced) do
		local x = inst
		while x and not x:IsA("PlayerGui") do
			if x:IsA("GuiObject") then
				x.Visible = true
			elseif x:IsA("ScreenGui") then
				x.Enabled = true
			end
			x = x.Parent
		end
	end
end

-- a frame shown on its own: { gui = "BS_GolfShot", name = "GolfScorecard", on = true }
function cmds.force(a)
	local inst = a.inst
	if not inst then
		local g = pg():FindFirstChild(tostring(a.gui))
		inst = g and g:FindFirstChild(tostring(a.name), true)
	end
	if not inst then return false end
	if a.on then
		local saved = { vis = {} }
		local x = inst
		while x and not x:IsA("PlayerGui") do
			if x:IsA("GuiObject") then
				table.insert(saved.vis, { x, x.Visible })
				x.Visible = true
			elseif x:IsA("ScreenGui") then
				table.insert(saved.vis, { x, x.Enabled })
				x.Enabled = true
			end
			x = x.Parent
		end
		forced[inst] = saved
	else
		local saved = forced[inst]
		if saved then
			for _, p in ipairs(saved.vis) do
				if p[1]:IsA("ScreenGui") then p[1].Enabled = p[2] else p[1].Visible = p[2] end
			end
		end
		forced[inst] = nil
	end
	settle(0.3)
	return true
end

--[[
	(2026-10-18): the shot meter (UI/ShotMeter), held in a test state by its
	client's own probe ("pose"): { probe = "BS_HoopProbe" | "BS_PuttProbe" |
	"BS_GolfProbe", f = 0..1, bands = "lo" | "hi" | "cap" | nil }, or
	{ probe = ..., off = true }. The frames it names are forced on (their
	client hides the meter away from a shot, every frame).
]]
function cmds.meter(a)
	local name = tostring(a and a.probe)
	local bf = Players.LocalPlayer:FindFirstChild(name)
	if not (bf and bf:IsA("BindableFunction")) then return { error = "no " .. name } end
	if a.off then
		pcall(function() (bf :: BindableFunction):Invoke("pose", nil) end)
		for _, inst in ipairs(posedBy[name] or {}) do pcall(cmds.force, { inst = inst, on = false }) end
		posedBy[name] = nil
		return true
	end
	local keep = (bf :: BindableFunction):Invoke("pose", { f = a.f, bands = a.bands })
	if typeof(keep) ~= "table" then return { error = name .. " pose: " .. tostring(keep) } end
	if not posedBy[name] then
		posedBy[name] = keep
		for _, inst in ipairs(keep) do cmds.force({ inst = inst, on = true }) end
	end
	settle(0.15)
	return true
end

function cmds.tutorial(what: string)
	local lp = Players.LocalPlayer
	if what == "start" then
		lp:SetAttribute("BS_ProbeSkipTutorial", nil)
		local T = mod("Tutorial")
		task.spawn(function() pcall(T.run, pg()) end)
		return true
	end
	-- held until the tutorial has torn down (it checks on its own clock)
	lp:SetAttribute("BS_ProbeSkipTutorial", true)
	local t0 = os.clock()
	while lp:GetAttribute("BS_Tutorial") == true and os.clock() - t0 < 10 do task.wait(0.1) end
	lp:SetAttribute("BS_ProbeSkipTutorial", nil)
	return lp:GetAttribute("BS_Tutorial") ~= true
end

function cmds.scan(a)
	task.wait(0.1)
	reassert()
	local roots = CornerLint.playerRoots()
	if a and a.roots then
		local keep = {}
		for _, r in ipairs(roots) do
			if table.find(a.roots, r.Name) then table.insert(keep, r) end
		end
		roots = keep
	end
	local found = CornerLint.scan(roots)
	local names = {}
	for _, r in ipairs(roots) do table.insert(names, r.Name) end
	return {
		count = CornerLint.count(found),
		text = CornerLint.format(found, (a and a.max) or 40),
		painted = CornerLint.last.painted,
		visible = CornerLint.last.visible,
		roots = names,
	}
end

-- how much a gui (or one named frame in it) is drawing right now: 0 when it
-- is off, hidden, or not there. A state's proof that it was on screen.
function cmds.shown(a)
	reassert()
	local g = pg():FindFirstChild(tostring(a.gui))
	if not g or (g:IsA("ScreenGui") and not g.Enabled) then return 0 end
	local inst = if a.name then g:FindFirstChild(tostring(a.name), true) else g
	if not inst then return 0 end
	local x = inst
	while x and x ~= g do
		if x:IsA("GuiObject") and not x.Visible then return 0 end
		x = x.Parent
	end
	CornerLint.scan({ inst })
	return CornerLint.last.painted
end

--[[
	REAL DEVICE (2026-10-21): every backdrop in the enabled guis must cover
	the screen and, grown by FullBleed.SIM, a device's insets.
]]
function cmds.bleed(a)
	task.wait(0.1)
	reassert()
	local roots = CornerLint.playerRoots()
	if a and a.roots then
		local keep = {}
		for _, r in ipairs(roots) do
			if table.find(a.roots, r.Name) then table.insert(keep, r) end
		end
		roots = keep
	end
	local found = FullBleed.scan(roots)
	return {
		count = FullBleed.count(found),
		text = FullBleed.format(found, (a and a.max) or 40),
		backdrops = FullBleed.last.backdrops,
		names = FullBleed.last.names,
	}
end

-- the paycheck (UI/Payday's own gui): a sample sheet, or closed
function cmds.payday(which: any)
	local Pd = mod("Payday")
	if not Pd then return false end
	if which then
		if not Pd.showNow then Pd.installStandalone() end
		if Pd.close then Pd.close() end
		Pd.showNow(Pd.sample(which == "LOST"))
		settle(0.6)
	elseif Pd.dismissAll then
		-- FLAKES (2026-10-22): a real sheet from an earlier suite's run end too, and
		-- one still pending (it shows DELAY s after it lands and covers every gui)
		Pd.dismissAll()
		settle(0.2)
	elseif Pd.close then
		Pd.close()
		settle(0.2)
	end
	return true
end

function P.run(cmd: string, arg: any?): any
	local f = cmds[cmd]
	if not f then return { error = "unknown command " .. tostring(cmd) } end
	return f(arg)
end

function P.start(context: any)
	if not RunService:IsStudio() then return end
	ctx = context
	P.ctx = context
	CornerLint.serve(function(cmd, arg)
		return P.run(cmd, arg)
	end)
	CornerLint.watch() -- Output warns the first time a square corner shows
	local bf = Instance.new("BindableFunction")
	bf.Name = "BS_CornerProbe"
	bf.OnInvoke = P.run
	bf.Parent = Players.LocalPlayer
end

return P
