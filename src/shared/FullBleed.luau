--!strict
--[[
	FullBleed — REAL DEVICE (2026-10-21). A backdrop covers the WHOLE screen,
	on every device, whatever the gui's insets.

	Her phone (14/17/19.png): the menu's grey, the terminal's dim and the
	paycheck's dark stopped short of the screen's edges. The cause: on a
	device with insets the camera's ViewportSize is the SAFE AREA (Studio's
	iPhone emulator: 750x381 inside a 874x401 screen), and canvases sized off
	it, or backdrops that are Scale(1, 1) of a gui on its device insets, are
	only that big. The fix is UI/Screen.fullBleed (paint past every edge);
	this is the check that keeps it fixed, the sibling of Shared.CornerLint.

	A BACKDROP is any painted GuiObject that is either tagged
	(BS_Backdrop = true: Screen.fullBleed sets it, Theme.scrim calls it) or
	covers its whole gui's area or BIG (97 %) of the screen both ways (so an
	untagged new scrim is caught too; a panel never does). What it covers is its own rect plus its
	BS_Bleed_* strips. It must cover:
	  1. the screen: the true screen (the ScreenInsets.None probe,
	     S4_ProbeFull), or the emulated one under a probe's
	     BS_EmulateViewport (pinned at the true top-left, as UI/Screen does);
	  2. under SIMULATED DEVICE INSETS: that rect, and its own gui's area,
	     grown by SIM (left/right 47, bottom 21, topbar 58: an iPhone in
	     landscape). A backdrop that is only as big as its gui says it is
	     fails here, because on a device the gui can be smaller than the
	     screen by exactly those insets.
	Offenders name the side that falls short and by how much.

	`FullBleed.scan(roots)` (client) -> { Offender }; `format` / `count` as
	CornerLint's. Driven by UI/CornerProbe's "bleed" command (UiCorners
	suite, "FullBleed: ..." tests).
]]

local Players = game:GetService("Players")

local F = {}

F.SIM = { left = 47, right = 47, top = 58, bottom = 21 }
F.BIG = 0.97
F.TOL = 1.0
-- path patterns that are allowed to stop short, each with its reason
F.ALLOW = {} :: { { pat: string, why: string } }

export type Rect = { x0: number, y0: number, x1: number, y1: number }
export type Offender = { path: string, side: string, short: number, sim: boolean, size: Vector2 }

local function rectOf(g: GuiObject): Rect
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	return { x0 = p.X, y0 = p.Y, x1 = p.X + s.X, y1 = p.Y + s.Y }
end

local function union(a: Rect, b: Rect): Rect
	return { x0 = math.min(a.x0, b.x0), y0 = math.min(a.y0, b.y0), x1 = math.max(a.x1, b.x1), y1 = math.max(a.y1, b.y1) }
end

local function grow(r: Rect, s: any): Rect
	return { x0 = r.x0 - s.left, y0 = r.y0 - s.top, x1 = r.x1 + s.right, y1 = r.y1 + s.bottom }
end

local function landed(o: Instance, prop: string): number
	local v = (o :: any)[prop]
	local rest = o:GetAttribute("BS_FadeRest_" .. prop)
	if type(rest) == "number" and rest < v then return rest end
	return v
end

local function paints(g: GuiObject): boolean
	if landed(g, "BackgroundTransparency") < 0.95 then return true end
	if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and (g :: any).Image ~= "" and landed(g, "ImageTransparency") < 0.95 then
		return true
	end
	return false
end

local function shown(g: GuiObject, root: Instance): boolean
	local x: Instance? = g
	while x and x ~= root do
		if x:IsA("GuiObject") and not x.Visible then return false end
		x = x.Parent
	end
	return true
end

local function relPath(g: Instance): string
	local parts = {}
	local x: Instance? = g
	while x and not x:IsA("PlayerGui") do
		table.insert(parts, 1, x.Name)
		x = x.Parent
	end
	return table.concat(parts, ".")
end
F.path = relPath

-- The screen in abs px: the true one (the None probe), or the emulated one.
function F.screenRect(): Rect?
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then return nil end
	local probe = pg:FindFirstChild("S4_ProbeFull")
	local f = probe and probe:FindFirstChildWhichIsA("GuiObject")
	if not f then return nil end
	local r = rectOf(f)
	local e = pg:GetAttribute("BS_EmulateViewport")
	if typeof(e) == "Vector2" and e.X >= 64 and e.Y >= 64 then
		r = { x0 = r.x0, y0 = r.y0, x1 = r.x0 + e.X, y1 = r.y0 + e.Y }
	end
	return r
end

-- What a backdrop covers: itself plus its bleed strips (when they paint).
function F.covers(g: GuiObject): Rect
	local r = rectOf(g)
	for _, c in ipairs(g:GetChildren()) do
		if c:IsA("GuiObject") and string.sub(c.Name, 1, 9) == "BS_Bleed_" and c.Visible and (paints(c) or paints(g)) then -- the strips follow g (caught mid fade-in)
			r = union(r, rectOf(c))
		end
	end
	return r
end

local function allowed(path: string): boolean
	for _, a in ipairs(F.ALLOW) do
		if string.find(path, a.pat) then return true end
	end
	return false
end

function F.isBackdrop(g: GuiObject, screen: Rect, ga: Rect?): boolean
	if g:GetAttribute("BS_Backdrop") == true then return true end
	local r = rectOf(g)
	-- as big as its whole gui (a Scale(1, 1) scrim, the class that broke)
	if ga and ga.x1 - ga.x0 > 64 and r.x0 <= ga.x0 + F.TOL and r.y0 <= ga.y0 + F.TOL and r.x1 >= ga.x1 - F.TOL and r.y1 >= ga.y1 - F.TOL then
		return true
	end
	local sw, sh = screen.x1 - screen.x0, screen.y1 - screen.y0
	if sw <= 0 or sh <= 0 then return false end
	local w = math.min(r.x1, screen.x1) - math.max(r.x0, screen.x0)
	local h = math.min(r.y1, screen.y1) - math.max(r.y0, screen.y0)
	return w >= F.BIG * sw and h >= F.BIG * sh
end

local function check(out: { Offender }, path: string, have: Rect, need: Rect, sim: boolean, size: Vector2)
	local sides = {
		{ "left", have.x0 - need.x0 },
		{ "top", have.y0 - need.y0 },
		{ "right", need.x1 - have.x1 },
		{ "bottom", need.y1 - have.y1 },
	}
	for _, s in ipairs(sides) do
		if (s[2] :: number) > F.TOL then
			table.insert(out, { path = path, side = s[1] :: string, short = s[2] :: number, sim = sim, size = size })
		end
	end
end

F.last = { backdrops = 0, names = {} :: { string } }

function F.scan(roots: { Instance }): { Offender }
	local out: { Offender } = {}
	local screen = F.screenRect()
	F.last = { backdrops = 0, names = {} }
	if not screen then return out end
	for _, root in ipairs(roots) do
		if root:IsA("ScreenGui") and root.Enabled then
			local sg = root :: ScreenGui
			-- the gui's own area, abs px
			local ga: Rect = { x0 = sg.AbsolutePosition.X, y0 = sg.AbsolutePosition.Y, x1 = sg.AbsolutePosition.X + sg.AbsoluteSize.X, y1 = sg.AbsolutePosition.Y + sg.AbsoluteSize.Y }
			for _, d in ipairs(sg:GetDescendants()) do
				if d:IsA("GuiObject") and string.sub(d.Name, 1, 9) ~= "BS_Bleed_" and d.AbsoluteRotation == 0 then
					local g = d :: GuiObject
					if paints(g) and shown(g, sg) and F.isBackdrop(g, screen, ga) then
						-- a backdrop inside a backdrop is the outer one's business
						local inner = false
						local x = g.Parent
						while x and x ~= sg do
							if x:IsA("GuiObject") and x:GetAttribute("BS_Backdrop") == true then inner = true break end
							x = x.Parent
						end
						if not inner then
							local path = relPath(g)
							F.last.backdrops += 1
							table.insert(F.last.names, path)
							if not allowed(path) then
								local have = F.covers(g)
								check(out, path, have, screen, false, g.AbsoluteSize)
								check(out, path, have, grow(union(screen, ga), F.SIM), true, g.AbsoluteSize)
							end
						end
					end
				end
			end
		end
	end
	return out
end

function F.format(found: { Offender }, max: number?): string
	local lines = { string.format("offenders=%d backdrops=%d", #found, F.last.backdrops) }
	for i, o in ipairs(found) do
		if i > (max or 40) then break end
		table.insert(lines, string.format("%s %s short %.1fpx%s (%dx%d)", o.path, o.side, o.short,
			if o.sim then " under simulated insets" else " of the screen", o.size.X, o.size.Y))
	end
	return table.concat(lines, "\n")
end

-- one per backdrop + side (the plain and the simulated check name the same side)
function F.count(found: { Offender }): number
	local seen, n = {}, 0
	for _, o in ipairs(found) do
		local k = o.path .. "|" .. o.side
		if not seen[k] then
			seen[k] = true
			n += 1
		end
	end
	return n
end

return F
