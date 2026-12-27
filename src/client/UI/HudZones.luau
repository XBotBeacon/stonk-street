--!strict
--[[
	HudZones — MOBILE HUD v2 (2026-10-14). The screen authority for a
	landscape phone: where each piece of the HUD may draw, in REAL screen px
	(origin the screen's true top-left, notch included), and what it must
	never draw over. The approved zone map is docs/mockups/mobile_hud/
	sheet.png §5 (mock.html: stripBox / centreBox / heatChip / zoneMap).

	  strip     the top strip (DAY, clock, quota, BANK): centred on the safe
	            area, clear of Roblox's buttons; on a narrow phone (667x375)
	            it drops to STRIP.W_NARROW and stays centred
	  toast     one line under the strip (the quota warning, beat toasts)
	  centre    the centre slot: one item at a time (HudQueue)
	  status    the heat chip, top-right
	  hotbar    bottom-left, as the hotbar draws itself (read only here)
	  phone     the put-away handset, bottom-right, left of the jump button
	  reserved  Roblox's buttons, the notches, the home bar, the jump button,
	            the thumbstick

	Works under a probe's emulation exactly like UI/Screen: BS_EmulateViewport
	(and BS_EmulateSafeX) on the gui or on PlayerGui. Under emulation Roblox's
	buttons are the phone's (Config.MOBILE_HUD.ROBLOX_BUTTONS, 230 x 44),
	not Studio's. Pure reads, no state.

	ONE HUD (2026-10-14), the owner: "for desktop I want you to use the same
	conventions as mobile ... I like the mobile version WAY better". With
	Config.MOBILE_HUD.DESKTOP on, a desktop window or an iPad runs the same
	design: HudZones.oneHud says so, and every rect here is the phone's
	numbers times ONE factor, HudZones.scale (the screen height / REF_H,
	clamped; 1.6 at 1393x841). Phones are always scale 1. Callers that draw
	fixed px multiply by `z.k`. DESKTOP = false is the rollback: the old
	desktop HUD, and these zones are only read on compact screens again.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Screen = require(script.Parent:WaitForChild("Screen"))
local InputHints = require(script.Parent:WaitForChild("InputHints"))

local HudZones = {}

export type Rect = { x: number, y: number, w: number, h: number }

local function cfg(): any
	return (Config :: any).MOBILE_HUD or {}
end
HudZones.cfg = cfg

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

-- ONE HUD (2026-10-14): the phone design runs on this screen (every phone;
-- desktop and iPad too while MOBILE_HUD.DESKTOP is on)
function HudZones.oneHud(gui: Instance?): boolean
	if Screen.isCompact(gui) then return true end
	return cfg().DESKTOP == true
end

-- ONE HUD (2026-10-14): the one factor the phone design is drawn at. 1 on a
-- phone; on a bigger screen its height / DESKTOP_SCALE.REF_H, clamped.
function HudZones.scale(gui: Instance?): number
	if Screen.isCompact(gui) or cfg().DESKTOP ~= true then return 1 end
	local D = cfg().DESKTOP_SCALE or {}
	local h = Screen.viewport(gui).Y
	return math.clamp(h / (tonumber(D.REF_H) or 525), tonumber(D.MIN) or 1, tonumber(D.MAX) or 1.8)
end

-- REAL DEVICE (2026-10-21): TopbarInset is in abs px (x from the safe
-- area's left, y from the strip's top); this is it on the TRUE screen
-- (Screen.topbarRect). It was read raw: on the emulator Roblox's buttons
-- "ended" at 208, not 270, and the free strip at 750, not 812, which put
-- the strip's centre and the Heat chip left of where they belong.
local function topbar(): Rect?
	local tb = Screen.topbarRect()
	if tb then
		return rect(tb.x0, tb.y0, tb.x1 - tb.x0, tb.y1 - tb.y0)
	end
	return nil
end

--[[
	Roblox's top-left buttons (menu, chat, mic) as a rect from the screen's
	top-left. A real device: GuiService.TopbarInset (its free area starts
	where the buttons end; its height is the strip's). Emulated, or when the
	engine does not say: the phone's 230 x 44.
]]
function HudZones.robloxButtons(gui: Instance?): Rect
	local rb = cfg().ROBLOX_BUTTONS or {}
	local w, h = tonumber(rb.W) or 230, tonumber(rb.H) or 44
	-- ONE HUD (2026-10-14): an emulated DESKTOP / iPad screen has a
	-- desktop's buttons (Studio's own TopbarInset when it says, else
	-- DESKTOP_BUTTONS), not the phone's
	local deskEmu = Screen.emulated(gui) ~= nil and not Screen.isCompact(gui)
	if deskEmu then
		local db = cfg().DESKTOP_BUTTONS or {}
		w, h = tonumber(db.W) or 208, tonumber(db.H) or 58
	end
	if not Screen.emulated(gui) or deskEmu then
		local tb = topbar()
		if tb then
			w = tb.x
			if tb.y + tb.h > 0 then h = tb.y + tb.h end
		end
	end
	return rect(0, 0, w, h)
end

-- A box `w` x `h`, its top at `y`, centred on the safe area's centre.
local function centred(cx: number, w: number, h: number, y: number): Rect
	return rect(math.floor(cx - w / 2 + 0.5), y, w, h)
end

function HudZones.get(gui: Instance?): any
	local C = cfg()
	local vp = Screen.viewport(gui)
	local W, H = vp.X, vp.Y
	-- ONE HUD (2026-10-14): every design number below is times k (1 on a phone)
	local k = HudZones.scale(gui)
	local function n(v: any, fallback: number): number
		return math.floor((tonumber(v) or fallback) * k + 0.5)
	end
	local sx = Screen.safeX(gui)
	local sb = Screen.safeBottom()
	local L, R, B = sx, W - sx, H - sb
	-- REAL DEVICE (2026-10-21): DEAD centre of the real screen (her ask), not
	-- of the safe area (the same unless a device's insets are lopsided)
	local cx = W / 2
	local rb = HudZones.robloxButtons(gui)

	-- a device's topbar can stop short of the right edge (Roblox's own
	-- right-hand buttons); the status chip stays left of it
	local topR = R
	if not Screen.emulated(gui) then
		local tb = topbar()
		if tb and tb.x + tb.w < W and tb.x + tb.w > rb.w then
			topR = math.min(topR, tb.x + tb.w)
		end
	end

	-- REAL DEVICE (2026-10-21): the strip, the chip and the centre slot are
	-- measured from the top of Roblox's strip, which starts under a device's
	-- own top inset (20 px on Studio's iPhone emulator; 0 on an iPhone in
	-- landscape, where nothing moves)
	local top = 0
	if not Screen.emulated(gui) then
		local tb = topbar()
		if tb and tb.y > 0 then top = tb.y end
	end

	-- the top strip: centred, or the narrow strip, never under the buttons
	local S = C.STRIP or {}
	local sw, sh, sy = n(S.W, 360), n(S.H, 36), top + n(S.Y, 4)
	local minX = rb.w + n(S.CLEAR, 8)
	local strip = centred(cx, sw, sh, sy)
	local narrow = false
	if strip.x < minX then
		narrow = true
		strip = centred(cx, n(S.W_NARROW, 188), sh, sy)
		if strip.x < minX then strip.x = minX end
	end

	local T = C.TOAST or {}
	local tw = math.min(n(T.W, 360), R - L - 16)
	local toast = centred(cx, tw, n(T.H, 24), sy + sh + n(T.GAP, 6))

	local CS = C.CENTRE or {}
	-- (REAL DEVICE 2026-10-21: and never closer than 20 under Roblox's buttons)
	local centre = centred(cx, math.min(n(CS.W, 400), R - L - 16), n(CS.H, 160), math.max(n(CS.Y, 78), rb.h + n(nil, 20)))

	local ST = C.STATUS or {}
	local stw, sth = n(ST.W, 96), n(ST.H, 28)
	local status = rect(topR - n(ST.EDGE, 4) - stw, top + n(ST.Y, 8), stw, sth)

	-- bottom row: the hotbar's own rule (Hotbar.client: 243 x 54, 8 in from
	-- the notch, 6.5 over the home bar) and the put-away phone
	local hotbar = rect(L + 8, math.floor(B - 6.5 - 54), 243, 54)
	if k ~= 1 then
		-- ONE HUD (2026-10-14): the desktop bar keeps its own size (52 of 841
		-- per key, Hotbar.client), docked bottom-left when DESKTOP_HOTBAR_LEFT
		local f = H / 841
		local hw, hh = math.floor(234 * f + 0.5), math.floor(52 * f + 0.5)
		local hx = if C.DESKTOP_HOTBAR_LEFT == true then L + math.floor(8 * k) else math.floor(W / 2 - hw / 2)
		hotbar = rect(hx, math.floor(B - 14 * f) - hh, hw, hh)
	end
	local jump = Screen.jumpRect(gui)
	local scale = (tonumber(C.PHONE_PEEK_SCALE) or 0.55) * k
	local pw = math.floor(320 * scale + 0.5)
	local peek = HudZones.phonePeek(gui)
	local phoneR = if jump then jump.x0 - 8 else R - n(nil, 20)
	local phone = rect(phoneR - pw, H - sb - peek, pw, peek + sb)

	-- reserved
	local stick: Rect? = nil
	if Screen.isTouch() then
		if Screen.emulated(gui) then
			stick = rect(L + 40, H - 150, 110, 110)
		else
			local z = InputHints.thumbZones()
			if z then stick = rect(z.left.x0, z.left.y0, z.left.x1 - z.left.x0, z.left.y1 - z.left.y0) end
		end
	end
	local reserved = {
		roblox = rb,
		notchL = if sx > 0 then rect(0, 0, sx, H) else nil,
		notchR = if sx > 0 then rect(W - sx, 0, sx, H) else nil,
		homeBar = if sb > 0 then rect(0, H - sb, W, sb) else nil,
		jump = if jump then rect(jump.x0, jump.y0, jump.x1 - jump.x0, jump.y1 - jump.y0) else nil,
		thumbstick = stick,
	}

	return {
		compact = Screen.isCompact(gui),
		k = k, -- ONE HUD (2026-10-14): the design's scale on this screen
		vp = vp,
		safe = { l = L, r = R, b = B, x = sx, bottom = sb },
		cx = cx,
		strip = strip,
		narrow = narrow,
		toast = toast,
		centre = centre,
		status = status,
		hotbar = hotbar,
		phone = phone,
		reserved = reserved,
	}
end

--[[
	The put-away phone's visible height, real px: the handset's 74 px peek
	at PHONE_PEEK_SCALE (41), and never less than a thumb (TAP_MIN) counted
	down to the screen's edge, so a phone with no home bar (667x375) still
	gets a 44 px target.
]]
function HudZones.phonePeek(gui: Instance?): number
	local C = cfg()
	local P = (Config :: any).PHONE or {}
	local scale = tonumber(C.PHONE_PEEK_SCALE) or 0.55
	local peek = math.floor((tonumber(P.PEEK) or 74) * scale + 0.5)
	local tap = tonumber(C.TAP_MIN) or 44
	local sb = Screen.safeBottom()
	-- ONE HUD (2026-10-14): the same peek, times the design's scale
	local k = HudZones.scale(gui)
	return math.floor(math.max(peek, tap - sb) * k + 0.5)
end

-- For probes: the zones as plain numbers (GuiDump companions).
function HudZones.describe(gui: Instance?): { [string]: any }
	local z = HudZones.get(gui)
	local out: { [string]: any } = { compact = z.compact, oneHud = HudZones.oneHud(gui), k = z.k, narrow = z.narrow, vp = { z.vp.X, z.vp.Y }, cx = z.cx }
	for _, k in ipairs({ "strip", "toast", "centre", "status", "hotbar", "phone" }) do
		local r = z[k]
		out[k] = { r.x, r.y, r.w, r.h }
	end
	local res = {}
	for k, r in pairs(z.reserved) do
		res[k] = { r.x, r.y, r.w, r.h }
	end
	out.reserved = res
	return out
end

return HudZones
