--[[
	guidump — serialise what a ScreenGui is DRAWING right now, for
	tools/guirender.py to redraw in headless Chrome. Studio's
	screen_capture does not work here, so this is how a UI pass gets
	looked at instead of only measured (docs/HANDOFF_2026-10-09.md §3).

	Run in the CLIENT datamodel via execute_luau, with the gui name in
	`GUI_NAME` (default "BrokeStreetMenu"). Returns JSON: the viewport
	and a tree of visible GuiObjects with their absolute boxes, rotation,
	fills, corner, gradient, stroke, text and image. Things outside the
	viewport or under an invisible ancestor are skipped.
]]
local GUI_NAME = "BrokeStreetMenu"
local ZOOM = 1
local HttpService = game:GetService("HttpService")
local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local gui = pg:FindFirstChild(GUI_NAME)
if not gui then return "{}" end

local cam = workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(0, 0)
local emu = gui:GetAttribute("BS_EmulateViewport")
if typeof(emu) == "Vector2" then vp = emu end
if vp.X < 64 then
	-- the camera can read (1, 1) from a probe; the gui's full-screen root
	-- knows the real size
	local root = gui:FindFirstChildWhichIsA("GuiObject")
	vp = if root then root.AbsoluteSize else Vector2.new(1280, 720)
end

local function c3(c) return c:ToHex() end
local function r2(v) return math.floor(v * 100 + 0.5) / 100 end

local function scaleOf(o)
	local s = 1
	local cur = o
	while cur and cur ~= gui do
		for _, ch in ipairs(cur:GetChildren()) do
			if ch:IsA("UIScale") then s *= ch.Scale end
		end
		cur = cur.Parent
	end
	return s
end

local function famOf(f)
	local fam = string.match(f.Family, "families/(.-)%.json") or f.Family
	return fam
end

local count = 0
local VPW, VPH = vp.X, vp.Y
local function dump(o)
	if not o.Visible then return nil end
	local p, s = o.AbsolutePosition, o.AbsoluteSize
	-- off screen (scrolled away): nothing of it can show
	if p.X > VPW or p.Y > VPH or p.X + s.X < 0 or p.Y + s.Y < 0 then
		if not o:IsA("ScrollingFrame") then return nil end
	end
	local n = {
		n = o.Name,
		x = math.floor(p.X + 0.5), y = math.floor(p.Y + 0.5), w = math.floor(s.X + 0.5), h = math.floor(s.Y + 0.5),
	}
	if o.Rotation ~= 0 then n.r = r2(o.Rotation) end
	if o.ZIndex ~= 1 then n.z = o.ZIndex end
	if o.BackgroundTransparency < 1 then n.bg = c3(o.BackgroundColor3); n.bt = r2(o.BackgroundTransparency) end
	if o.ClipsDescendants then n.clip = 1 end
	count += 1
	for _, ch in ipairs(o:GetChildren()) do
		if ch:IsA("UICorner") then
			n.cr = { r2(ch.CornerRadius.Scale), ch.CornerRadius.Offset }
		elseif ch:IsA("UIGradient") and ch.Enabled then
			local cs, ts = {}, {}
			for _, k in ipairs(ch.Color.Keypoints) do table.insert(cs, { r2(k.Time), c3(k.Value) }) end
			for _, k in ipairs(ch.Transparency.Keypoints) do table.insert(ts, { r2(k.Time), r2(k.Value) }) end
			n.gr = { r = ch.Rotation, c = cs, t = ts }
		elseif ch:IsA("UIStroke") and ch.Enabled then
			if ch.Transparency >= 1 then continue end
			n.st = { c = c3(ch.Color), t = r2(ch.Thickness), a = r2(ch.Transparency),
				m = if ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then "b" else "c" }
		end
	end
	if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
		local t = o
		local tx = if o:IsA("TextBox") and t.Text == "" then t.PlaceholderText else t.Text
		if tx ~= "" and t.TextTransparency < 1 then
			n.tx = tx
			n.ts = r2(if t.TextScaled then t.TextBounds.Y else t.TextSize * scaleOf(o))
			n.tc = c3(t.TextColor3)
			if t.TextTransparency > 0 then n.tt = r2(t.TextTransparency) end
			n.f = famOf(t.FontFace) .. ":" .. t.FontFace.Weight.Value
			n.a = string.sub(t.TextXAlignment.Name, 1, 1) .. string.sub(t.TextYAlignment.Name, 1, 1)
			if t.TextWrapped then n.wr = 1 end
			if t.RichText then n.rt = 1 end
		end
	end
	if o:IsA("ImageLabel") or o:IsA("ImageButton") then
		local im = o
		if im.Image ~= "" and im.ImageTransparency < 1 then
			n.im = string.match(im.Image, "%d+") or im.Image
			if im.ImageColor3 ~= Color3.new(1, 1, 1) then n.ic = c3(im.ImageColor3) end
			if im.ImageTransparency > 0 then n.it = r2(im.ImageTransparency) end
			if im.ImageRectSize.X > 0 then
				n.ir = { math.floor(im.ImageRectOffset.X), math.floor(im.ImageRectOffset.Y), math.floor(im.ImageRectSize.X), math.floor(im.ImageRectSize.Y) }
			end
			n.sc = string.sub(im.ScaleType.Name, 1, 2)
		end
	end
	local kids = {}
	for _, ch in ipairs(o:GetChildren()) do
		if ch:IsA("GuiObject") then
			local d = dump(ch)
			if d then table.insert(kids, d) end
		end
	end
	if #kids > 0 then n.k = kids end
	local drawn = n.bg or n.st or n.tx or n.im or o:IsA("ViewportFrame")
	if not drawn and not n.r and not n.clip then
		if #kids == 0 then return nil end
		return { promote = kids }
	end
	if o:IsA("ViewportFrame") then n.vpf = 1 end
	return n
end

local function flat(list)
	local out = {}
	for _, d in ipairs(list) do
		if d.promote then
			for _, k in ipairs(flat(d.promote)) do table.insert(out, k) end
		else
			if d.k then d.k = flat(d.k) end
			table.insert(out, d)
		end
	end
	return out
end

local roots = {}
for _, ch in ipairs(gui:GetChildren()) do
	if ch:IsA("GuiObject") then
		local d = dump(ch)
		if d then table.insert(roots, d) end
	end
end
local root = gui:FindFirstChildWhichIsA("GuiObject")
local origin = if root then { root.AbsolutePosition.X, root.AbsolutePosition.Y } else { 0, 0 }
return HttpService:JSONEncode({ vp = { vp.X, vp.Y }, origin = origin, zoom = ZOOM or 1, n = count, k = flat(roots) })
