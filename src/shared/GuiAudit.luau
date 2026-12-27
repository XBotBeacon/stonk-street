--[[
	GuiAudit — dev tooling for the PHONE pass (2026-10-11). Never called by
	the game. From a CLIENT execute_luau, after setting PlayerGui attribute
	BS_EmulateViewport (UI/Screen) and, for a phone, LocalPlayer attribute
	BS_ForceInput = "touch":

	    local A = require(game.ReplicatedStorage.Shared.GuiAudit)
	    A.print("hud_844x390.json", A.dump({ "BrokeStreetHUD", "BS_Hotbar" }))
	    return A.audit({ "BrokeStreetHUD", "BS_Hotbar" }, { modal = false })

	`dump` stacks several ScreenGuis (by DisplayOrder) into one GuiDump-shaped
	JSON in SCREEN coordinates (origin = the real top-left), for
	tools/guirender.py. `print` emits it in ~700-char chunks cut on UTF-8
	boundaries for tools/loggrab.py (HttpService is off in Play).

	`audit` measures what the player would see on the emulated screen:
	  * text  — effective px (TextBounds for scaled text), and whether it fits
	            its box (TextFits, or bounds wider/taller than the box when not
	            truncated)
	  * off   — visible text outside the screen or outside a clipping ancestor
	            (ScrollingFrames clip)
	  * lap   — two visible texts whose drawn bounds overlap (not nested)
	  * tap   — a visible, active button under 44 px in either dimension
	            without an S4_TouchPad (InputHints.hitPad) to grow it
	  * zone  — a button under Roblox's top-left buttons, in a notch strip
	            (BS_EmulateSafeX), or (opts.modal == false) on the jump button
	Returns a compact string: counts, then up to `opts.max` (40) lines.
]]
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")

local GuiDump = require(script.Parent:WaitForChild("GuiDump"))

local A = {}

local function pg(): PlayerGui
	return Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
end

local function inset(): number
	local ok, v = pcall(function() return GuiService:GetGuiInset().Y end)
	return if ok and typeof(v) == "number" then v else 0
end

local function viewport(): Vector2
	local e = pg():GetAttribute("BS_EmulateViewport")
	if typeof(e) == "Vector2" then return e end
	return workspace.CurrentCamera.ViewportSize
end

function A.dump(names: { string }): string
	local list = {}
	for _, n in ipairs(names) do
		local g = pg():FindFirstChild(n)
		if g and g:IsA("ScreenGui") and g.Enabled then table.insert(list, g) end
	end
	table.sort(list, function(a, b) return a.DisplayOrder < b.DisplayOrder end)
	local vp = viewport()
	local out = { vp = { vp.X, vp.Y }, origin = { 0, -inset() }, zoom = 1, n = 0, k = {} }
	for i, g in ipairs(list) do
		local ok, j = pcall(GuiDump.dump, g.Name, 1)
		if ok then
			local d = HttpService:JSONDecode(j)
			out.n += d.n or 0
			for _, k in ipairs(d.k or {}) do
				k.z = i * 1000 + (k.z or 1)
				table.insert(out.k, k)
			end
		end
	end
	return HttpService:JSONEncode(out)
end

-- 700-char chunks, never splitting a UTF-8 sequence
function A.print(tag: string, s: string)
	local parts = {}
	local i = 1
	while i <= #s do
		local j = math.min(i + 699, #s)
		while j < #s do
			local b = string.byte(s, j + 1)
			if b < 0x80 or b >= 0xC0 then break end
			j -= 1
		end
		table.insert(parts, string.sub(s, i, j))
		i = j + 1
	end
	for n, p in ipairs(parts) do
		print(("@@D %s %d/%d %s|"):format(tag, n, #parts, p))
	end
end

local function shown(o: Instance): boolean
	local cur: Instance? = o
	while cur do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("ScreenGui") then return cur.Enabled end
		cur = cur.Parent
	end
	return false
end

local function clipRect(o: GuiObject, top: number): (number, number, number, number)
	-- the screen, narrowed by every clipping ancestor
	local vp = viewport()
	local x0, y0, x1, y1 = 0, 0, vp.X, vp.Y
	local cur = o.Parent
	while cur and cur:IsA("GuiObject") do
		if cur.ClipsDescendants or cur:IsA("ScrollingFrame") then
			local p, s = cur.AbsolutePosition, cur.AbsoluteSize
			x0, y0 = math.max(x0, p.X), math.max(y0, p.Y + top)
			x1, y1 = math.min(x1, p.X + s.X), math.min(y1, p.Y + s.Y + top)
		end
		cur = cur.Parent
	end
	return x0, y0, x1, y1
end

local function textOf(o: Instance): string?
	if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
		local t = o :: TextLabel
		if t.Text ~= "" and t.TextTransparency < 0.95 and not string.match(t.Text, "^%s+$") then
			return t.Text
		end
	end
	return nil
end

function A.audit(names: { string }, opts: any?): string
	opts = opts or {}
	local max = opts.max or 40
	local top = inset()
	local vp = viewport()
	local W, H = vp.X, vp.Y
	local safeX = tonumber(pg():GetAttribute("BS_EmulateSafeX")) or 0
	local barL = 0
	pcall(function() barL = GuiService.TopbarInset.Min.X end)
	if barL <= 0 then barL = 150 end
	local small = math.min(W, H) <= 500
	local jump = if small then { W - 95, H - 90, W - 25, H - 20 } else { W - 170, H - 210, W - 50, H - 90 }
	local minPx = opts.minPx or (if H < 600 then 11 else 13)

	local issues = {}
	local counts = { text = 0, small = 0, fit = 0, off = 0, lap = 0, tap = 0, zone = 0 }
	local minSeen = math.huge
	local texts = {}
	local function add(kind: string, line: string)
		counts[kind] += 1
		if #issues < max then table.insert(issues, kind .. " " .. line) end
	end
	local function path(o: Instance): string
		local s = o.Name
		local p = o.Parent
		local n = 0
		while p and not p:IsA("ScreenGui") and n < 3 do
			s = p.Name .. "." .. s
			p = p.Parent
			n += 1
		end
		return s
	end

	for _, n in ipairs(names) do
		local g = pg():FindFirstChild(n)
		if not (g and g:IsA("ScreenGui") and g.Enabled) then continue end
		for _, o in ipairs(g:GetDescendants()) do
			if not o:IsA("GuiObject") or not shown(o) then continue end
			local p, s = o.AbsolutePosition, o.AbsoluteSize
			local x0, y0 = p.X, p.Y + top
			local x1, y1 = x0 + s.X, y0 + s.Y
			local cx0, cy0, cx1, cy1 = clipRect(o, top)
			-- entirely clipped away (scrolled out, off the emulated screen):
			-- not drawn, not audited
			if x1 <= cx0 or y1 <= cy0 or x0 >= cx1 or y0 >= cy1 then continue end
			local tx = textOf(o)
			if tx then
				local t = o :: TextLabel
				counts.text += 1
				local px = GuiDump.textPx(t) -- real px (TextBounds is a LINE height)
				local eff = math.floor(px * 10 + 0.5) / 10
				minSeen = math.min(minSeen, eff)
				if eff < minPx then add("small", ("%.1fpx %s %q"):format(eff, path(o), string.sub(tx, 1, 24))) end
				local tb = t.TextBounds
				local over = (not t.TextFits) or (t.TextTruncate == Enum.TextTruncate.None
					and (tb.X > s.X + 2 or tb.Y > s.Y + 2))
				if over and t.TextTruncate == Enum.TextTruncate.None then
					add("fit", ("%s %q box %dx%d text %dx%d"):format(path(o), string.sub(tx, 1, 24), s.X, s.Y, tb.X, tb.Y))
				end
				-- the drawn text rect
				local ax = t.TextXAlignment
				local ay = t.TextYAlignment
				local bw, bh = math.min(tb.X, s.X), math.min(tb.Y, s.Y)
				local rx = if ax == Enum.TextXAlignment.Left then x0 elseif ax == Enum.TextXAlignment.Right then x1 - bw else x0 + (s.X - bw) / 2
				local ry = if ay == Enum.TextYAlignment.Top then y0 elseif ay == Enum.TextYAlignment.Bottom then y1 - bh else y0 + (s.Y - bh) / 2
				-- a row half scrolled out of a ScrollingFrame is how scrolling
				-- looks; only the screen and fixed clips count
				local inScroll = o:FindFirstAncestorWhichIsA("ScrollingFrame") ~= nil
				if not inScroll and (rx < cx0 - 1 or ry < cy0 - 1 or rx + bw > cx1 + 1 or ry + bh > cy1 + 1) then
					add("off", ("%s %q at %d,%d %dx%d clip %d,%d-%d,%d"):format(path(o), string.sub(tx, 1, 20), rx, ry, bw, bh, cx0, cy0, cx1, cy1))
				end
				table.insert(texts, { o = o, x0 = rx, y0 = ry, x1 = rx + bw, y1 = ry + bh, z = o.ZIndex, tx = tx })
			end
			if o:IsA("GuiButton") and o.Active and o.Name ~= "S4_TouchPad" and s.X > 0 then
				local padded = o:FindFirstChild("S4_TouchPad")
				local ex, ey = s.X, s.Y
				if padded and (padded :: GuiObject).Visible then
					ex, ey = math.max(ex, 44), math.max(ey, 44)
				end
				-- thumbs only on a phone; a mouse keeps the exact edge
				if H < 600 and (ex < 44 - 0.5 or ey < 44 - 0.5) then
					add("tap", ("%s %dx%d"):format(path(o), s.X, s.Y))
				end
				local function hit(a0, b0, a1, b1)
					return x0 < a1 and x1 > a0 and y0 < b1 and y1 > b0
				end
				if hit(0, 0, barL, top) then add("zone", ("%s under Roblox buttons"):format(path(o))) end
				if safeX > 0 and (x0 < safeX or x1 > W - safeX) then add("zone", ("%s in notch (x %d-%d)"):format(path(o), x0, x1)) end
				if opts.modal == false and hit(jump[1], jump[2], jump[3], jump[4]) then
					add("zone", ("%s on jump button"):format(path(o)))
				end
			end
		end
	end
	-- overlaps between texts that are not nested in one another
	for i = 1, #texts do
		local a = texts[i]
		for j = i + 1, #texts do
			local b = texts[j]
			if a.o:IsAncestorOf(b.o) or b.o:IsAncestorOf(a.o) then continue end
			local ix = math.min(a.x1, b.x1) - math.max(a.x0, b.x0)
			local iy = math.min(a.y1, b.y1) - math.max(a.y0, b.y0)
			if ix > 2 and iy > 2 then
				-- a drop shadow / stroke copy of the same string is not a clash
				if a.tx == b.tx then continue end
				add("lap", ("%q x %q (%dx%d)"):format(string.sub(a.tx, 1, 18), string.sub(b.tx, 1, 18), ix, iy))
			end
		end
	end
	local head = ("vp %dx%d inset %d barL %d safeX %d | texts %d minPx %.1f | small %d fit %d off %d lap %d tap %d zone %d"):format(
		W, H, top, barL, safeX, counts.text, if minSeen == math.huge then 0 else minSeen,
		counts.small, counts.fit, counts.off, counts.lap, counts.tap, counts.zone)
	return head .. "\n" .. table.concat(issues, "\n")
end

return A
