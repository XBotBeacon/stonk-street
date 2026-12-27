--[[
	GuiDump — dev tooling. Serialises what a ScreenGui is DRAWING for
	tools/guirender.py to redraw in headless Chrome (Studio's screen_capture
	does not work here). From a CLIENT execute_luau:

	    return require(game.ReplicatedStorage.Shared.GuiDump)("BrokeStreetMenu", 1)

	Set the gui's BS_EmulateViewport attribute (Vector2) first to lay the
	menu out for another window. Never called by the game.

	`GuiDump.textPx(label)` is the real px a label's glyphs are drawn at
	(GuiAudit uses it too). MEASURED 2026-10-11: TextBounds is in real px
	(after UIScale), and for a scaled label it is the LINE height, which is
	the font size times the face's line ratio (RobotoMono ~1.3, Oswald ~1.0)
	and, wrapped, several lines' worth. Reading it as the font size drew
	monospace numbers 30% too big and wrapped paragraphs enormous.
]]
local TextService = game:GetService("TextService")

local ratioCache: { [string]: number } = {}
local wrapCache: { [string]: number } = {}
local function boundsAt(text: string, face: Font, size: number, width: number): Vector2?
	local prm = Instance.new("GetTextBoundsParams")
	prm.Text = text
	prm.Font = face
	prm.Size = size
	prm.Width = width
	local ok, v = pcall(function() return TextService:GetTextBoundsAsync(prm) end)
	return if ok then v else nil
end
local function lineRatio(face: Font): number
	local key = face.Family .. face.Weight.Name .. face.Style.Name
	local r = ratioCache[key]
	if r then return r end
	local v = boundsAt("Hg", face, 100, 1e5)
	r = if v and v.Y > 0 then v.Y / 100 else 1
	ratioCache[key] = r
	return r
end
local function uiScaleOf(o: Instance): number
	local s = 1
	local cur: Instance? = o
	while cur and not cur:IsA("LayerCollector") do
		for _, ch in ipairs(cur:GetChildren()) do
			if ch:IsA("UIScale") then s *= ch.Scale end
		end
		cur = cur.Parent
	end
	return s
end
local function textPx(t: TextLabel): number
	local k = uiScaleOf(t)
	if not t.TextScaled then
		-- a UITextSizeConstraint clamps a fixed size too (measured: TextSize 8
		-- under a 13 floor draws at 13)
		local sz = t.TextSize
		local tc = t:FindFirstChildOfClass("UITextSizeConstraint")
		if tc then sz = math.clamp(sz, tc.MinTextSize, math.max(tc.MaxTextSize, tc.MinTextSize)) end
		return sz * k
	end
	local hReal = t.TextBounds.Y
	if hReal <= 0 then return 0 end
	local hLoc = hReal / k
	local size = hLoc / lineRatio(t.FontFace)
	-- only a label that reads 16+ tall can be two lines of legible text;
	-- GetTextBoundsAsync is slow, so anything shorter is one line (cached)
	local boxW0 = t.AbsoluteSize.X / k
	local key = t.Text .. "|" .. t.FontFace.Family .. t.FontFace.Weight.Name .. "|" .. math.floor(boxW0) .. "|" .. math.floor(hLoc)
	local hit = wrapCache[key]
	if hit then return hit * k end
	-- 2026-10-11 (night verify): Theme.text sets RichText on every label, so
	-- "not RichText" skipped every wrapped body (drawn as one giant line);
	-- only real markup is unmeasurable here
	if t.TextWrapped and not (t.RichText and string.find(t.Text, "<", 1, true)) and size >= 16 then
		local boxW = boxW0
		local one = boundsAt(t.Text, t.FontFace, math.max(1, math.floor(size)), 1e5)
		if one and one.X > boxW + 1 then
			-- it wrapped: the largest size whose wrapped height is the height drawn
			local lo, hi = 1, math.max(1, math.floor(size))
			while lo < hi do
				local mid = (lo + hi + 1) // 2
				local b = boundsAt(t.Text, t.FontFace, mid, boxW)
				if b and b.Y <= hLoc + 1 then lo = mid else hi = mid - 1 end
			end
			size = lo
		end
	end
	wrapCache[key] = size
	return size * k
end

local function dumpGui(GUI_NAME: string?, ZOOM: number?): string
	GUI_NAME = GUI_NAME or "BrokeStreetMenu"
	local HttpService = game:GetService("HttpService")
	local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local gui = pg:FindFirstChild(GUI_NAME)
	if not gui then return "{}" end

	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(0, 0)
	-- the gui's own emulation, else PlayerGui's (UI/Screen: every HUD module)
	local emu = gui:GetAttribute("BS_EmulateViewport")
	if typeof(emu) ~= "Vector2" then emu = pg:GetAttribute("BS_EmulateViewport") end
	if typeof(emu) == "Vector2" then vp = emu end
	if vp.X < 64 then
		-- the camera can read (1, 1) from a probe; the gui's full-screen root
		-- knows the real size
		local root = gui:FindFirstChildWhichIsA("GuiObject")
		vp = if root then root.AbsoluteSize else Vector2.new(1280, 720)
	end

	local function c3(c) return c:ToHex() end
	local function r2(v) return math.floor(v * 100 + 0.5) / 100 end


	local function famOf(f)
		local fam = string.match(f.Family, "families/(.-)%.json") or f.Family
		return fam
	end

	local count = 0
	local VPW, VPH = vp.X, vp.Y
	-- 2026-10-11: AbsolutePosition is measured below Roblox's topbar strip,
	-- so the screen's top edge is at the root's y (-58), not 0. Culling at 0
	-- dropped everything drawn INSIDE the strip (the phone top bar).
	-- (PHONE pass) The screen's top edge is -inset for EVERY gui: a gui that
	-- does not ignore the inset has its root at 0, and the compact HUD draws
	-- above it, in the strip. Reading the root's y culled all of that.
	local okI, insetY = pcall(function() return game:GetService("GuiService"):GetGuiInset().Y end)
	local OX = 0
	local OY = if okI and typeof(insetY) == "number" then -insetY else 0
	-- REAL DEVICE (2026-10-21): on a device with insets (Studio's iPhone
	-- emulator) abs (0, 0) is the safe area's left under the strip, not the
	-- screen's corner, and the camera is the safe area. The ScreenInsets.None
	-- probe is the true screen: its corner is the origin, its size the screen.
	local probe = pg:FindFirstChild("S4_ProbeFull")
	local pf = probe and probe:FindFirstChildWhichIsA("GuiObject")
	if pf and pf.AbsoluteSize.X >= 64 then
		OX, OY = pf.AbsolutePosition.X, pf.AbsolutePosition.Y
		if typeof(emu) ~= "Vector2" then vp = pf.AbsoluteSize end
		VPW, VPH = vp.X, vp.Y
	end
	local function dump(o)
		if not o.Visible then return nil end
		local p, s = o.AbsolutePosition, o.AbsoluteSize
		local q = p - Vector2.new(OX, OY)   -- on-screen position, for culling only
		-- off screen (scrolled away): nothing of it can show
		if q.X > VPW or q.Y > VPH or q.X + s.X < 0 or q.Y + s.Y < 0 then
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
				-- CORNERS (2026-10-18): the offset in real px (a UIScale scales it)
				n.cr = { r2(ch.CornerRadius.Scale), r2(ch.CornerRadius.Offset * uiScaleOf(o)) }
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
				local px = textPx(t)
				n.ts = r2(px)
				n.tc = c3(t.TextColor3)
				if t.TextTransparency > 0 then n.tt = r2(t.TextTransparency) end
				n.f = famOf(t.FontFace) .. ":" .. t.FontFace.Weight.Value
				n.a = string.sub(t.TextXAlignment.Name, 1, 1) .. string.sub(t.TextYAlignment.Name, 1, 1)
				-- wrap only what Roblox actually drew on several lines: a
				-- TextScaled label is always TextWrapped, and the web stand-in
				-- fonts are a hair wider, so "wrapped" one-liners broke in two
				if t.TextWrapped and (string.find(t.Text, "\n") or (px > 0 and t.TextBounds.Y > px * lineRatio(t.FontFace) * 1.5)) then
					n.wr = 1
				end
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
	local origin = { OX, OY }
	return HttpService:JSONEncode({ vp = { vp.X, vp.Y }, origin = origin, zoom = ZOOM or 1, n = count, k = flat(roots) })
end

-- still called as require(GuiDump)("Name", zoom)
return setmetatable({ textPx = textPx, dump = dumpGui }, {
	__call = function(_, name: string?, zoom: number?): string
		return dumpGui(name, zoom)
	end,
})
