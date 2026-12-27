--!strict
--[[
	HudQueue — MOBILE HUD v2 (2026-10-14). One pop-up at a time on a phone.

	The owner, on her emulated iPhone: "the screen's so cluttered", "we need
	a better management system". Every system popped things up on its own,
	so at a day start the DAY card, a market event, an INBOX email and a call
	all landed on one 390-tall screen. The approved rule (docs/mockups/
	mobile_hud/sheet.png, "The queue"):

	  CENTRE SLOT, one item, highest priority first (FIFO inside a priority)
	    0  CUTIN  an arrest, a liquidation: cuts in, pushes the current
	              item back to the front of the queue
	    1  DAY    the DAY title card, 3 s
	    2  CALL   the call card until tapped, 8 s at most, then a missed call
	    3  EVENT  a market event push, 4 s (and THE FIRM's other pushes)
	  Anything that waits more than STALE (20) s is no longer news: its
	  `stale` hook drops it into the phone.
	  While the trading terminal is open only cut-ins start; the rest wait
	  (and go stale into the phone like anything else).

	  FLAVOUR never pops up on a phone: HudQueue.flavour posts it into the
	  phone (Phone:message / :post, with the badge on the put-away strip).

	Only runs on compact screens: callers check HudQueue.active() and keep
	their desktop paths untouched when it is false.
	ONE HUD (2026-10-14): active on desktop and iPad too while
	Config.MOBILE_HUD.DESKTOP is on (HudZones.oneHud).

	An item:
	  { key = "event",            -- optional: a second push with the same key
	                              --   replaces the queued one, or takes over the
	                              --   slot in place if that one is showing
	    pri = HudQueue.PRI.EVENT,
	    hold = 4,                 -- seconds on screen; nil = until HudQueue.done
	    maxHold = 8,              -- with hold nil: the most it may stay up
	    show = function(item) end,  -- it has the slot (again, after a cut-in)
	    hide = function(item) end,  -- it lost the slot (time, done, cut-in)
	    stale = function(item) end, -- it waited too long: into the phone
	  }
	Module state is shared by every LocalScript on the client (one require
	cache), the same way Phone.get() is.

	ONE HUD (2026-10-15), the loose ends (HANDOFF §14):
	  * Terminal:setVisible (the desk terminal only, never the tutorial's
	    demo) calls HudQueue.setTerminalOpen. The HUD steps aside through
	    HudQueue.onAside (HUD.client: the strip, the hotbar, the phone).
	  * An item showing when the terminal opens is PAUSED: it leaves the
	    slot with the time it had left and waits at the front of its line.
	    It resumes on close, or, after STALE s waiting, drops to the phone.
	    An item with `overTerminal = true` draws over the terminal and is
	    not paused.
	  * A cut-in with `line` (its one-line text) shows as a slim line across
	    the terminal's header while the terminal is open (Terminal:cutinLine)
	    and switches between the line and its full self as the terminal
	    opens and closes.
	  * HudQueue.toast: one line in the HUD's toast lane (Alerts), for the
	    modules that used to draw their own toast (MoneyCard).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HudZones = require(script.Parent:WaitForChild("HudZones")) -- ONE HUD (2026-10-14)

local HudQueue = {}

HudQueue.PRI = { CUTIN = 0, DAY = 1, CALL = 2, EVENT = 3 }

local function Q(): any
	return ((Config :: any).MOBILE_HUD or {}).QUEUE or {}
end

function HudQueue.seconds(name: string, fallback: number): number
	return tonumber(Q()[name]) or fallback
end

local gui: Instance? = nil
local phone: any = nil
local pendingFlavour: { any } = {}

local queue: { any } = {}
local current: any = nil
local termWas = false -- ONE HUD (2026-10-15): the desk terminal, as last seen
local asideFns: { (boolean) -> () } = {}
local asideNow = false
local toaster: any = nil
local seq = 0
local pumping = false
local log: { any } = {} -- probes: the last few things that happened

local function note(what: string, item: any)
	table.insert(log, { at = os.clock(), what = what, key = item and item.key, pri = item and item.pri })
	if #log > 24 then table.remove(log, 1) end
end

-- The gui the compact rule is read on (the HUD overlay), so a probe's
-- BS_EmulateViewport on that gui counts.
function HudQueue.setGui(g: Instance)
	gui = g
end

-- The live phone (HUD.client's). Flavour that arrived before it did is
-- posted now.
function HudQueue.setPhone(p: any)
	phone = p
	local waiting = pendingFlavour
	pendingFlavour = {}
	for _, f in ipairs(waiting) do
		HudQueue.flavour(f)
	end
end

function HudQueue.phone(): any
	return phone
end

function HudQueue.active(): boolean
	local g = gui
	if not g then
		local pl = Players.LocalPlayer
		g = pl and pl:FindFirstChildOfClass("PlayerGui")
	end
	return HudZones.oneHud(g) -- ONE HUD (2026-10-14): was Screen.isCompact
end

local function deskTerminal(): any
	local ok, t = pcall(function()
		local T = require(script.Parent:WaitForChild("Terminal")) :: any
		return T.get()
	end)
	return if ok then t else nil
end

local function terminalOpen(): boolean
	local ok, open = pcall(function()
		local t = deskTerminal()
		return t ~= nil and t:isVisible()
	end)
	return ok and open == true
end

local function safe(fn: any, item: any)
	if type(fn) ~= "function" then return end
	local ok, err = pcall(fn, item)
	if not ok then warn("[HudQueue] " .. tostring(item and item.key) .. ": " .. tostring(err)) end
end

--[[
	ONE HUD (2026-10-15): an item's two looks. A cut-in that carries a
	`line` is drawn as a line across the desk terminal's header while the
	terminal is open (the mock: cut-ins "as a line across the terminal
	header", not under it); anything else is its own show / hide.
]]
local function showItem(item: any)
	if item.pri == HudQueue.PRI.CUTIN and type(item.line) == "string" and terminalOpen() then
		local t = deskTerminal()
		if t and t.cutinLine then
			item._mode = "line"
			local ok, tok = pcall(function() return t:cutinLine(item.line, item.lineTone) end)
			item._lineTok = if ok then tok else nil
			return
		end
	end
	item._mode = "full"
	safe(item.show, item)
end

local function hideItem(item: any)
	if item._mode == "line" then
		local t = deskTerminal()
		if t and t.clearCutinLine then
			pcall(function() t:clearCutinLine(item._lineTok) end)
		end
	else
		safe(item.hide, item)
	end
	item._mode = nil
end

local function hideCurrent()
	local c = current
	if not c then return end
	current = nil
	hideItem(c)
end

local function start(item: any)
	current = item
	item.shownAt = os.clock()
	local hold = tonumber(item.hold)
	if hold == nil then
		hold = tonumber(item.maxHold)
	end
	-- ONE HUD (2026-10-15): a paused item comes back with the time it had left
	if item.remaining ~= nil then
		hold = math.max(tonumber(item.remaining) or 0, 0.5)
		item.remaining = nil
	end
	if item.pri == HudQueue.PRI.CUTIN then
		hold = math.min(hold or math.huge, HudQueue.seconds("CUTIN_MAX", 14))
	end
	item.endsAt = if hold then item.shownAt + hold else nil
	note("show", item)
	showItem(item)
end

-- The next item: lowest pri, then oldest. Returns its index.
local function pick(blocked: boolean): number?
	local best: number? = nil
	for i, it in ipairs(queue) do
		if not blocked or it.pri == HudQueue.PRI.CUTIN then
			local b = best and queue[best]
			if not b or it.pri < b.pri or (it.pri == b.pri and it.order < b.order) then
				best = i
			end
		end
	end
	return best
end

--[[
	ONE HUD (2026-10-15): the desk terminal opened or closed. Opening pauses
	what is showing (a cut-in moves onto the terminal's header instead);
	closing moves a cut-in back to its full self. Paused items resume from
	the queue in the usual order.
]]
local function syncTerminal(open: boolean)
	if open == termWas then return end
	termWas = open
	local c = current
	if not c then return end
	local now = os.clock()
	if c.pri == HudQueue.PRI.CUTIN then
		-- the same cut-in in its other look, for the time it has left
		hideItem(c)
		note(if open then "toLine" else "toFull", c)
		showItem(c)
		return
	end
	-- an item drawn over the terminal (`overTerminal`, e.g. SAY IT on its
	-- DisplayOrder 21 layer) keeps the slot
	if open and c.overTerminal ~= true then
		current = nil
		hideItem(c)
		c.remaining = if c.endsAt then math.max(c.endsAt - now, 0.5) else nil
		c.queuedAt = now
		seq += 1
		c.order = -seq -- the front of its priority
		note("pause", c)
		table.insert(queue, c)
	end
end

local function pump()
	local now = os.clock()
	syncTerminal(terminalOpen())
	-- the showing item ran out
	local c = current
	if c and c.endsAt and now >= c.endsAt then
		note("expire", c)
		hideCurrent()
		if type(c.expired) == "function" then safe(c.expired, c) end
	end
	-- anything that has waited too long drops to the phone
	local staleAfter = HudQueue.seconds("STALE", 20)
	for i = #queue, 1, -1 do
		local it = queue[i]
		if now - it.queuedAt > staleAfter then
			table.remove(queue, i)
			note("stale", it)
			safe(it.stale, it)
		end
	end
	if current then return end
	local i = pick(terminalOpen())
	if i then
		start(table.remove(queue, i))
	end
end

local function ensurePump()
	if pumping then return end
	pumping = true
	task.spawn(function()
		while true do
			local ok, err = pcall(pump)
			if not ok then warn("[HudQueue] " .. tostring(err)) end
			task.wait(0.1)
		end
	end)
end

function HudQueue.push(item: any): any
	ensurePump()
	seq += 1
	item.order = seq
	item.queuedAt = os.clock()
	item.pri = tonumber(item.pri) or HudQueue.PRI.EVENT
	note("push", item)

	-- the same thing again: take over in place, or replace the queued one
	if item.key ~= nil then
		local c = current
		if c and c.key == item.key then
			current = item
			item.shownAt = os.clock()
			local hold = tonumber(item.hold) or tonumber(item.maxHold)
			item.endsAt = if hold then item.shownAt + hold else nil
			note("replace", item)
			-- ONE HUD (2026-10-15): in the slot's current look (a header line
			-- while the terminal is open)
			showItem(item)
			return item
		end
		for i, it in ipairs(queue) do
			if it.key == item.key then
				item.order = it.order
				queue[i] = item
				return item
			end
		end
	end

	-- a cut-in pushes whatever is showing back to the front of its line
	local c = current
	if item.pri == HudQueue.PRI.CUTIN and c and c.pri ~= HudQueue.PRI.CUTIN then
		note("pushback", c)
		hideCurrent()
		c.queuedAt = os.clock()
		c.order = -seq -- the front of its priority
		table.insert(queue, c)
	end
	table.insert(queue, item)
	pump()
	return item
end

-- The showing item is finished (a call was answered). Safe to call twice.
function HudQueue.done(item: any)
	if current == item then
		note("done", item)
		hideCurrent()
		pump()
		return
	end
	local i = table.find(queue, item)
	if i then table.remove(queue, i) end
end

-- Drop everything with this key, showing or waiting, without its stale hook.
function HudQueue.remove(key: string)
	for i = #queue, 1, -1 do
		if queue[i].key == key then table.remove(queue, i) end
	end
	if current and current.key == key then
		note("remove", current)
		hideCurrent()
		pump()
	end
end

function HudQueue.current(): any
	return current
end

--[[
	Flavour into the phone, never on screen: `app` "MESSAGES" (default),
	"NEWS" (a payload for Phone:post) or "CALLS" (Phone:logCall). Returns
	false when there is no phone (a caller can fall back to its own drawing).
]]
function HudQueue.flavour(f: any): boolean
	if type(f) ~= "table" then return false end
	local p = phone
	if not p then
		if #pendingFlavour < 20 then table.insert(pendingFlavour, f) end
		return false
	end
	local app = string.upper(tostring(f.app or "MESSAGES"))
	local ok = pcall(function()
		if app == "NEWS" then
			p:post(f.payload or f)
		elseif app == "CALLS" then
			p:logCall({ caller = f.from or f.caller, text = f.text, status = f.status, timestamp = os.time() })
		else
			p:message({ from = f.from or "THE FIRM", text = f.text, tint = f.tint, timestamp = os.time() })
		end
	end)
	note("flavour:" .. app, { key = tostring(f.from) })
	return ok
end

--[[
	ONE HUD (2026-10-15): the desk terminal says when it opens and closes
	(Terminal:setVisible, the desk instance only). The HUD steps aside (one
	HUD only, Config.MOBILE_HUD.TERMINAL_ASIDE) and the slot pauses.
]]
function HudQueue.setTerminalOpen(open: boolean)
	local aside = open and HudQueue.active() and ((Config :: any).MOBILE_HUD or {}).TERMINAL_ASIDE ~= false
	if aside ~= asideNow then
		asideNow = aside
		for _, fn in ipairs(asideFns) do
			local ok, err = pcall(fn, aside)
			if not ok then warn("[HudQueue] aside: " .. tostring(err)) end
		end
	end
	ensurePump()
	local ok, err = pcall(syncTerminal, open)
	if not ok then warn("[HudQueue] " .. tostring(err)) end
	if not open then pcall(pump) end
end

-- ONE HUD (2026-10-15): `fn(aside)` whenever the HUD should step aside or come back
function HudQueue.onAside(fn: (boolean) -> ())
	table.insert(asideFns, fn)
	if asideNow then pcall(fn, true) end
end

function HudQueue.aside(): boolean
	return asideNow
end

--[[
	ONE HUD (2026-10-15): one line in the HUD's toast lane (under the strip)
	for a module that used to draw its own toast. HUD.client hands over
	Alerts' toast. Returns false when there is no lane (one HUD off, or not
	built yet), so the caller can draw its own.
]]
function HudQueue.setToaster(fn: any)
	toaster = fn
end

function HudQueue.toast(text: string, seconds: number?, colour: Color3?): boolean
	local fn = toaster
	if type(fn) ~= "function" or not HudQueue.active() then return false end
	local ok = pcall(fn, text, seconds, colour)
	note("toast", { key = text })
	return ok
end

-- For probes: what is showing, what waits, what just happened.
function HudQueue.snapshot(): any
	local now = os.clock()
	local waiting = {}
	for _, it in ipairs(queue) do
		table.insert(waiting, { key = it.key, pri = it.pri, waited = now - it.queuedAt, paused = it.remaining ~= nil })
	end
	local c = current
	return {
		active = HudQueue.active(),
		current = c and { key = c.key, pri = c.pri, shownFor = now - (c.shownAt or now), left = c.endsAt and (c.endsAt - now), mode = c._mode } or nil,
		waiting = waiting,
		log = log,
		terminalOpen = terminalOpen(),
		aside = asideNow, -- ONE HUD (2026-10-15)
	}
end

return HudQueue
