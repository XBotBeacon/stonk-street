--!nonstrict
--[[
	CornerLint — CORNERS (2026-10-18). Finds square corners poking out of
	rounded UI. Dev tooling; the game never calls it.

	The bug it exists for: the put-away phone showed a dark SQUARE block at
	its top-left, outside the gold-stroked rounded handset. A filled child
	(the Peek strip) sat in the glass's corner with no UICorner of its own,
	and ClipsDescendants clips to the parent's RECTANGLE, never to its
	UICorner. Anything shaped like that is found here, measured in real px:

	  corner  (a) a descendant with a visible background (BackgroundTransparency
	              < 0.95, or an Image) whose rectangle reaches into a rounded
	              ancestor's corner square (r x r) and whose own corner is too
	              square to stay inside the ancestor's rounded outline
	  clip    (b) the same, where the rounded ancestor clips its descendants:
	              the clip is rectangular, so the leak is still drawn
	  stroke  (c) the same, where the rounded ancestor carries a UIStroke: the
	              square corner is drawn over (or outside) the stroke

	"Rounded ancestor" = an ancestor with a UICorner (radius > 0.5 px) whose
	outline can be SEEN: it has a visible background, a visible UIStroke, or it
	clips. A child that overhangs the ancestor's rectangle by more than 2 px
	beside that corner (a badge hung on an icon's corner) is decoration, not a
	leak, and is skipped. Rotated objects are skipped (their AbsolutePosition
	is the unrotated box).

	Everything is measured in the real px the player sees (AbsolutePosition /
	AbsoluteSize, UICorner offsets times every UIScale above). A corner the
	clipping rectangle cuts is square, whatever its own UICorner says.

	    local L = require(game.ReplicatedStorage.Shared.CornerLint)
	    local found = L.scan({ playerGui.BrokeStreetOverlay })   -- { offender }
	    print(L.format(found))

	The suite (src/server/Dev/Tests/UiCorners.luau) drives the client through
	ReplicatedStorage.BS_UiProbe (Studio only, answered by `L.serve()` with
	UI/CornerProbe's driver, started by HUD.client): every ScreenGui in every
	state at the four sizes. `L.watch()` also warns in Output, in any Studio
	playtest, the first time a leak appears.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local L = {}

L.TOL = 1.0 -- px: anti-aliasing; a leak under 1 px cannot be seen
L.OVERHANG = 2 -- px past the ancestor's rectangle that makes a child decoration

--[[
	Intentional cases. `path` is a Lua pattern matched against the offender's
	path under PlayerGui ("BrokeStreetOverlay.Phone.Screen.Peek"); `anc`
	(optional) against the rounded ancestor's path. Each has a reason.
]]
L.ALLOW = {
	{
		path = "%.Tex_GLOW$",
		reason = "glow_circle.png is a soft radial glow: alpha 0 over its outer 20% (65 of 324 px), so its "
			.. "square corners are clear pixels; the measured leak is at most 6 px of a 181 px piece",
	},
} :: { { path: string, anc: string?, reason: string } }

-- ── geometry ─────────────────────────────────────────────────────────
type Rect = { x0: number, y0: number, x1: number, y1: number }

local function rectOf(g: GuiObject): Rect
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	return { x0 = p.X, y0 = p.Y, x1 = p.X + s.X, y1 = p.Y + s.Y }
end

local function inter(a: Rect, b: Rect?): Rect
	if not b then return a end
	return {
		x0 = math.max(a.x0, b.x0),
		y0 = math.max(a.y0, b.y0),
		x1 = math.min(a.x1, b.x1),
		y1 = math.min(a.y1, b.y1),
	}
end

-- The UIScale product from `g` up to its ScreenGui (UIScale scales its
-- parent and everything under it).
local function scaleOf(g: Instance): number
	local s = 1
	local x: Instance? = g
	while x and not x:IsA("LayerCollector") do
		local u = x:FindFirstChildOfClass("UIScale")
		if u then s *= u.Scale end
		x = x.Parent
	end
	return s
end

-- The radius Roblox draws, in real px: Scale is of the shorter side, the
-- offset is UIScaled, and it never exceeds half the shorter side.
function L.radiusOf(g: GuiObject, scale: number?): number
	local c = g:FindFirstChildOfClass("UICorner")
	if not c then return 0 end
	local s = g.AbsoluteSize
	local short = math.min(s.X, s.Y)
	local r = c.CornerRadius.Scale * short + c.CornerRadius.Offset * (scale or scaleOf(g))
	return math.clamp(r, 0, short / 2)
end

-- A transparency as it will land: Theme.fade records each part's resting
-- look as BS_FadeRest_<prop> attributes, so a card caught mid fade-in (or a
-- Studio that is not rendering, where tweens never step) is measured as it
-- will be drawn, not as the invisible first frame.
local function landed(o: Instance, prop: string): number
	local v = (o :: any)[prop]
	local rest = o:GetAttribute("BS_FadeRest_" .. prop)
	if type(rest) == "number" and rest < v then return rest end
	return v
end

local function strokeOf(g: GuiObject): UIStroke?
	for _, ch in ipairs(g:GetChildren()) do
		if
			ch:IsA("UIStroke")
			and ch.Enabled
			and landed(ch, "Transparency") < 0.95
			and ch.Thickness > 0
			-- Contextual on a non-text object strokes its border too
			and (ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Border or not (g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox")))
		then
			return ch
		end
	end
	return nil
end

-- Does `g` paint anything rectangular? (text alone does not)
local function paints(g: GuiObject): boolean
	if landed(g, "BackgroundTransparency") < 0.95 then return true end
	if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and g.Image ~= "" and landed(g, "ImageTransparency") < 0.95 then
		return true
	end
	if g:IsA("ViewportFrame") and g.ImageTransparency < 0.95 then return true end
	return false
end

--[[
	How far (px) a rounded rect E pokes outside a rounded rect A's outline at
	one corner of A. Mirrored so every corner is A's top-left: A's corner at
	(0, 0), its arc centre (R, R). E is given in that frame with its own
	radius `re` at the matching corner (0 when clipped square).
	Samples E's outline inside A's corner square: the arc, the two edges.
]]
local function leak(R: number, ex: number, ey: number, re: number, ew: number, eh: number): number
	local worst = -math.huge
	local function at(px: number, py: number)
		if px >= R or py >= R then return end -- outside the corner square
		local d = math.sqrt((R - px) ^ 2 + (R - py) ^ 2) - R
		if d > worst then worst = d end
	end
	-- the arc (or the bare corner point)
	if re <= 0.01 then
		at(ex, ey)
	else
		for i = 0, 16 do
			local a = (i / 16) * (math.pi / 2)
			at(ex + re - re * math.cos(a), ey + re - re * math.sin(a))
		end
	end
	-- the straight edges from the arc's ends toward A's corner square edge
	local step = 0.5
	local x = ex + re
	while x < math.min(R, ex + ew) do
		at(x, ey)
		x += step
	end
	local y = ey + re
	while y < math.min(R, ey + eh) do
		at(ex, y)
		y += step
	end
	return worst
end

local CORNERS = { "TL", "TR", "BL", "BR" }

-- E's (effective) rect and A's rect mirrored into A's top-left frame for `k`.
local function mirror(k: string, a: Rect, e: Rect): (number, number, number, number)
	-- returns ex, ey (E's corner nearest A's corner k, in A's frame), and the
	-- overhang of E past A on the two sides of that corner (x, y)
	if k == "TL" then
		return e.x0 - a.x0, e.y0 - a.y0, a.x0 - e.x0, a.y0 - e.y0
	elseif k == "TR" then
		return a.x1 - e.x1, e.y0 - a.y0, e.x1 - a.x1, a.y0 - e.y0
	elseif k == "BL" then
		return e.x0 - a.x0, a.y1 - e.y1, a.x0 - e.x0, e.y1 - a.y1
	else
		return a.x1 - e.x1, a.y1 - e.y1, e.x1 - a.x1, e.y1 - a.y1
	end
end

-- Is E's corner k its own (not cut by a clip)?
local function ownCorner(k: string, own: Rect, e: Rect): boolean
	local ex = if k == "TL" or k == "BL" then math.abs(e.x0 - own.x0) < 0.5 else math.abs(e.x1 - own.x1) < 0.5
	local ey = if k == "TL" or k == "TR" then math.abs(e.y0 - own.y0) < 0.5 else math.abs(e.y1 - own.y1) < 0.5
	return ex and ey
end

local function relPath(g: Instance): string
	local parts = {}
	local x: Instance? = g
	while x and not x:IsA("PlayerGui") and x ~= game do
		table.insert(parts, 1, x.Name)
		x = x.Parent
	end
	return table.concat(parts, ".")
end
L.path = relPath

local function allowed(path: string, anc: string): string?
	for _, a in ipairs(L.ALLOW) do
		if string.find(path, a.path) and (a.anc == nil or string.find(anc, a.anc)) then return a.reason end
	end
	return nil
end

export type Offender = {
	kind: string,
	path: string,
	anc: string,
	corner: string,
	size: Vector2,
	overlap: number,
	R: number,
	own: number,
	need: number?,
	scale: number,
	allow: string?,
}

--[[
	Scan ScreenGuis (or any GuiObjects) as the player sees them now. Only
	enabled guis and Visible chains are looked at. Returns every offender,
	allowlisted ones included with `allow` set (L.format leaves them out of
	the count).
]]
function L.scan(roots: { Instance }, opts: { [string]: any }?): { Offender }
	local tol = (opts and opts.tol) or L.TOL
	local out: { Offender } = {}
	local stats = { visible = 0, painted = 0 }
	L.last = stats -- what the last scan looked at (a probe proves a state drew)

	type Anc = { g: GuiObject, rect: Rect, R: number, clips: boolean, stroke: boolean, path: string }

	local function visit(g: Instance, clip: Rect?, ancs: { Anc }, rotated: boolean)
		if g:IsA("LayerCollector") then
			if g:IsA("ScreenGui") and not g.Enabled then return end
			for _, ch in ipairs(g:GetChildren()) do visit(ch, nil, {}, false) end
			return
		end
		if not g:IsA("GuiObject") then
			if g:IsA("Folder") then
				for _, ch in ipairs(g:GetChildren()) do visit(ch, clip, ancs, rotated) end
			end
			return
		end
		local o = g :: GuiObject
		if not o.Visible then return end
		if o:IsA("CanvasGroup") and o.GroupTransparency >= 0.95 then return end
		local rot = rotated or math.abs(o.Rotation) > 0.01
		stats.visible += 1
		if paints(o) then stats.painted += 1 end
		local own = rectOf(o)
		local scale = scaleOf(o)

		-- (1) this object against every rounded ancestor
		if not rot and paints(o) and #ancs > 0 then
			local e = inter(own, clip)
			if e.x1 - e.x0 >= 1 and e.y1 - e.y0 >= 1 then
				local re = L.radiusOf(o, scale)
				for _, a in ipairs(ancs) do
					for _, k in ipairs(CORNERS) do
						local ex, ey, ox, oy = mirror(k, a.rect, e)
						if ex < a.R and ey < a.R and ox <= L.OVERHANG and oy <= L.OVERHANG then
							local r = if ownCorner(k, own, e) then re else 0
							local ew, eh = e.x1 - e.x0, e.y1 - e.y0
							local lk = leak(a.R, ex, ey, r, ew, eh)
							if lk > tol then
								-- the smallest own radius that would fit (if the corner is its own)
								local need = nil
								if ownCorner(k, own, e) then
									local lo = r
									while lo <= a.R + 0.01 and leak(a.R, ex, ey, lo, ew, eh) > tol do lo += 0.5 end
									need = lo
								end
								local kind = if a.clips then "clip" elseif a.stroke then "stroke" else "corner"
								local path = relPath(o)
								table.insert(out, {
									kind = kind,
									path = path,
									anc = a.path,
									corner = k,
									size = o.AbsoluteSize,
									overlap = math.floor(lk * 10 + 0.5) / 10,
									R = math.floor(a.R * 10 + 0.5) / 10,
									own = math.floor(r * 10 + 0.5) / 10,
									need = need,
									scale = scale,
									allow = allowed(path, a.path),
								})
							end
						end
					end
				end
			end
		end

		-- (2) what this object passes down
		local nextClip = clip
		if o.ClipsDescendants or o:IsA("ScrollingFrame") then nextClip = inter(own, clip) end
		local nextAncs = ancs
		local R = if rot then 0 else L.radiusOf(o, scale)
		if R > 0.5 then
			local st = strokeOf(o) ~= nil
			if paints(o) or st or o.ClipsDescendants then
				nextAncs = table.clone(ancs)
				table.insert(nextAncs, {
					g = o,
					rect = own,
					R = R,
					clips = o.ClipsDescendants,
					stroke = st,
					path = relPath(o),
				})
			end
		end
		-- a ScrollingFrame's canvas moves; its children are compared to their
		-- own clip only (the frame), which is what the player sees
		for _, ch in ipairs(o:GetChildren()) do visit(ch, nextClip, nextAncs, rot) end
	end

	for _, r in ipairs(roots) do visit(r, nil, {}, false) end
	return out
end

-- Every enabled ScreenGui under the local PlayerGui (the probe/test guis left out).
function L.playerRoots(): { Instance }
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local roots = {}
	if not pg then return roots end
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled and not string.match(g.Name, "^S4_Probe") and g.Name ~= "Freecam" then
			table.insert(roots, g)
		end
	end
	return roots
end

-- One line per offender (deduplicated by path + corner), allowlisted ones last.
function L.format(found: { Offender }, max: number?): string
	local lines, seen, bad, ok = {}, {}, 0, 0
	for _, f in ipairs(found) do
		local key = f.path .. "|" .. f.corner .. "|" .. f.anc
		if not seen[key] then
			seen[key] = true
			if f.allow then
				ok += 1
			else
				bad += 1
				if #lines < (max or 60) then
					table.insert(
						lines,
						string.format(
							"%s %s %s %dx%d over %.1fpx  in %s r=%.1f own=%.1f need=%s (x%.2f)",
							f.kind,
							f.corner,
							f.path,
							f.size.X,
							f.size.Y,
							f.overlap,
							f.anc,
							f.R,
							f.own,
							if f.need then string.format("%.1f", f.need) else "clipped",
							f.scale
						)
					)
				end
			end
		end
	end
	table.insert(lines, 1, string.format("offenders=%d allowed=%d", bad, ok))
	return table.concat(lines, "\n")
end

-- Unique, non-allowlisted offenders.
function L.count(found: { Offender }): number
	local seen, n = {}, 0
	for _, f in ipairs(found) do
		local key = f.path .. "|" .. f.corner .. "|" .. f.anc
		if not f.allow and not seen[key] then
			seen[key] = true
			n += 1
		end
	end
	return n
end

--[[
	The Studio watchdog: every `interval` s (default 4) it scans the enabled
	guis and warns ONCE per new leak, so a square corner shows up in Output
	during any Studio playtest, before a suite is ever run. Studio only;
	UI/CornerProbe starts it.
]]
function L.watch(interval: number?)
	if not RunService:IsStudio() or not RunService:IsClient() or L._watching then return end
	L._watching = true
	local warned: { [string]: boolean } = {}
	task.spawn(function()
		while true do
			task.wait(interval or 4)
			local ok, found = pcall(L.scan, L.playerRoots())
			if ok then
				for _, f in ipairs(found) do
					local key = f.path .. "|" .. f.corner .. "|" .. f.anc
					if not f.allow and not warned[key] then
						warned[key] = true
						warn(
							string.format(
								"[CornerLint] square corner: %s %s %s pokes %.1f px out of %s (r %.1f, own %.1f, needs %s)",
								f.kind,
								f.corner,
								f.path,
								f.overlap,
								f.anc,
								f.R,
								f.own,
								if f.need then string.format("%.1f", f.need) else "an unclipped corner"
							)
						)
					end
				end
			end
		end
	end)
end

--[[
	── the client probe (Studio only) ───────────────────────────────────
	The suite makes ReplicatedStorage.BS_UiProbe (a RemoteFunction); this
	answers it. `driver(cmd, arg)` is supplied by the caller (HUD.client),
	which owns the UI objects: it puts a gui in a state and returns true.
	Commands answered here:
	    "scan"            -> L.format of every enabled ScreenGui, and the count
	                         (when no driver is given)
	    anything else     -> driver(cmd, arg) (UI/CornerProbe)
]]
function L.serve(driver: ((string, any) -> any)?)
	if not RunService:IsStudio() or not RunService:IsClient() then return end
	local function hook(f: Instance)
		if not f:IsA("RemoteFunction") then return end
		(f :: RemoteFunction).OnClientInvoke = function(cmd: string?, arg: any?)
			if cmd == "scan" and not driver then
				task.wait(0.1)
				local found = L.scan(L.playerRoots())
				return { count = L.count(found), text = L.format(found, (arg and arg.max) or 40) }
			end
			if not driver then return { error = "no driver" } end
			local ok, res = pcall(driver, cmd or "", arg)
			if not ok then return { error = tostring(res) } end
			return res
		end
	end
	local existing = ReplicatedStorage:FindFirstChild("BS_UiProbe")
	if existing then hook(existing) end
	ReplicatedStorage.ChildAdded:Connect(function(c)
		if c.Name == "BS_UiProbe" then hook(c) end
	end)
end

return L
