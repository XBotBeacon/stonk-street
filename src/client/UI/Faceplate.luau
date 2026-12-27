--!nonstrict
--[[
	Faceplate — GRR MONDAYS' post (playtest 2026-10-03, W2).

	The teddy bear has photographed the inked player. Every player's phone
	(the game's own handset, UI/Phone — not a look-alike) slides up into
	FACEPLATE: an original, unbranded social feed with a blue header and no
	logo. The bear types GRR MONDAYS, the photo (the player's headshot, framed,
	with a few small white-out splats at its edges — never over the face;
	the TV card's look) is attached, he presses SEND,
	the post goes up and the likes and comments come in. Then the phone goes
	back to whatever it was doing.

	It is one more app screen on the phone, built with the phone's own frame
	(_appFrame: back, title, rule), its navy glass and fixed-pixel text (the
	handset is a fixed-pixel object scaled by one UIScale; nothing here is
	under 14 px). FACEPLATE has no home tile: it only opens for the bear.

	    Faceplate.play(phone, packet)   -- { userId, display, text, poster, handle, likes, comments, hold }
	    Faceplate.stop(phone)           -- the bell
	    Faceplate.state(phone)          -- probes: what is on the screen
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
-- 2026-10-04: the owner's sounds (Config.SOUND_USE: FACEPLATE_TYPING,
-- FACEPLATE_SEND, GRR_POST), global on this player's machine
local SoundBank: any = (function()
	local ok, mod = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoundBank", 5) :: ModuleScript)
	end)
	return if ok and mod then mod else nil
end)()
local function sfx(key: string, opts: any?): Sound?
	if not SoundBank then return nil end
	local ok, s = pcall(SoundBank.playUse, key, nil, opts)
	return if ok then s else nil
end
local C = Theme.C

local Faceplate = {}

local BLUE = Color3.fromRGB(46, 88, 168)        -- the header band: blue-ish, no logo
local BLUE_DEEP = Color3.fromRGB(30, 62, 124)
local PAPER = Color3.fromRGB(250, 248, 240)     -- the photo's print border
local WHITE_OUT = Color3.fromRGB(252, 251, 246) -- correction fluid (P1, 2026-10-04)
local SPLAT_EDGE = Color3.fromRGB(214, 212, 204)
local BEAR = Color3.fromRGB(176, 118, 62)
local BEAR_LIGHT = Color3.fromRGB(232, 196, 148)

-- The comment text's face (P1, 2026-10-04). Theme.FACE.BODY is GothamSSm
-- REGULAR, whose space at 15 px measures 3 px against a 4 px "i": narrower
-- than the gaps between its own letters, so "who is this" drew as
-- "whoisthis". The spaces were in the string (TextBounds 69 vs 63 px); the
-- font swallowed them. Medium at 16 px has a 4+ px space and reads.
local SAID_FACE = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)

local token = 0
local built: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

local function frame(parent: Instance, name: string, colour: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or C.PANEL
	f.BackgroundTransparency = if colour then 0 else 1
	f.Parent = parent
	return f
end

local function corner(f: Instance, r: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = f
end

-- Fixed-size text, the phone's way (no TextScaled).
local function text(parent: Instance, face: Font, size: number, colour: Color3, str: string): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = face
	t.TextScaled = false
	t.TextWrapped = false
	t.TextSize = size
	t.TextColor3 = colour
	t.Text = str
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.Parent = parent
	return t
end

-- The bear's avatar: a honey circle, two ears, a pale muzzle. Drawn, not an image.
local function bearFace(parent: Instance, pos: UDim2, size: UDim2): Frame
	local holder = frame(parent, "BearAvatar")
	holder.Position, holder.Size = pos, size
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = holder
	for _, x in ipairs({ 0.02, 0.62 }) do
		local ear = frame(holder, "Ear", BEAR)
		ear.Position = UDim2.fromScale(x, 0)
		ear.Size = UDim2.fromScale(0.36, 0.36)
		corner(ear, UDim.new(0.5, 0))
	end
	local head = frame(holder, "Head", BEAR)
	head.Position = UDim2.fromScale(0.08, 0.12)
	head.Size = UDim2.fromScale(0.84, 0.84)
	corner(head, UDim.new(0.5, 0))
	local muzzle = frame(head, "Muzzle", BEAR_LIGHT)
	muzzle.Position = UDim2.fromScale(0.3, 0.5)
	muzzle.Size = UDim2.fromScale(0.4, 0.32)
	corner(muzzle, UDim.new(0.5, 0))
	local nose = frame(muzzle, "Nose", C.BG)
	nose.Position = UDim2.fromScale(0.32, 0.1)
	nose.Size = UDim2.fromScale(0.36, 0.36)
	corner(nose, UDim.new(0.5, 0))
	for _, x in ipairs({ 0.26, 0.62 }) do
		local eye = frame(head, "Eye", C.BG)
		eye.Position = UDim2.fromScale(x, 0.32)
		eye.Size = UDim2.fromScale(0.12, 0.12)
		corner(eye, UDim.new(0.5, 0))
	end
	return holder
end

-- The photo (P1, 2026-10-04): a clean framed headshot on a navy card, a
-- square print with a paper border, the face untouched, and a light white-out
-- splat overlay: a few small splats and flecks at the edges, clipped to the
-- print. (Was: a cyan wash plus four huge unclipped cyan blobs over the face.)
-- { x, y, size } in the print's scale; sizes are width (height via aspect)
local SPLATS = {
	{ -0.05, -0.04, 0.2 }, { 0.87, 0.04, 0.12 }, { 0.88, 0.74, 0.17 },
	{ -0.04, 0.82, 0.13 }, { 0.42, 0.95, 0.1 },
}
local FLECKS = { { 0.2, 0.08 }, { 0.8, 0.24 }, { 0.07, 0.5 }, { 0.9, 0.55 }, { 0.68, 0.9 }, { 0.26, 0.88 } }

local function splat(parent: Instance, name: string, x: number, y: number, size: number)
	local f = frame(parent, name, WHITE_OUT)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(size, size)
	f.ZIndex = 4
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = f
	corner(f, UDim.new(0.5, 0))
	local st = Instance.new("UIStroke")
	st.Color = SPLAT_EDGE
	st.Thickness = 1
	st.Parent = f
	return f
end

local function photo(parent: Instance, pos: UDim2, size: UDim2): ImageLabel
	local card = frame(parent, "PhotoCard", C.PANEL)
	card.Position, card.Size = pos, size
	card.ClipsDescendants = true
	corner(card, UDim.new(0, 10))
	local print = frame(card, "Print", PAPER)
	print.AnchorPoint = Vector2.new(0.5, 0.5)
	print.Position = UDim2.fromScale(0.5, 0.5)
	print.Size = UDim2.fromScale(0.9, 0.9)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = print
	local img = Instance.new("ImageLabel")
	img.Name = "Photo"
	img.Position = UDim2.fromScale(0.05, 0.05)
	img.Size = UDim2.fromScale(0.9, 0.9)
	img.BackgroundColor3 = Color3.fromRGB(196, 206, 222)
	img.BorderSizePixel = 0
	img.ScaleType = Enum.ScaleType.Fit
	img.ImageColor3 = Color3.new(1, 1, 1)
	img.ClipsDescendants = true
	img.Parent = print
	for i, sp in ipairs(SPLATS) do splat(img, "Splat" .. i, sp[1], sp[2], sp[3]) end
	for i, fl in ipairs(FLECKS) do splat(img, "Fleck" .. i, fl[1], fl[2], 0.035) end
	return img
end

-- Who posted: the avatar, the name, the handle (or "Just now").
local function byline(parent: Instance, ui: any, key: string)
	bearFace(parent, UDim2.fromScale(0.05, 0.02), UDim2.fromScale(0.13, 0.13))
	local name = text(parent, Theme.FACE.BOLD, 17, C.INK, "")
	name.Position = UDim2.fromScale(0.22, 0.025)
	name.Size = UDim2.fromScale(0.74, 0.05)
	local sub = text(parent, Theme.FACE.BODY, 14, C.DIM, "")
	sub.Position = UDim2.fromScale(0.22, 0.075)
	sub.Size = UDim2.fromScale(0.74, 0.045)
	ui[key .. "Name"] = name
	ui[key .. "Sub"] = sub
end

local function build(phone: any): any
	local root, content = phone:_appFrame("FACEPLATE")
	local ui: any = { root = root }
	local header = root:FindFirstChild("Header")
	if header then
		header.BackgroundColor3 = BLUE
		header.BackgroundTransparency = 0
		ui.header = header
	end

	-- ── compose ────────────────────────────────────────────────────
	local compose = frame(content, "Compose")
	compose.Size = UDim2.fromScale(1, 1)
	ui.compose = compose
	byline(compose, ui, "c")
	local field = frame(compose, "Field", C.FIELD)
	field.Position = UDim2.fromScale(0.05, 0.155)
	field.Size = UDim2.fromScale(0.9, 0.1)
	corner(field, UDim.new(0, 10))
	local fs = Instance.new("UIStroke")
	fs.Color = C.EDGE
	fs.Thickness = 1.4
	fs.Parent = field
	local typed = text(field, Theme.FACE.BOLD, 22, C.INK, "")
	typed.Position = UDim2.fromScale(0.05, 0)
	typed.Size = UDim2.fromScale(0.9, 1)
	ui.typed = typed
	ui.cPhoto = photo(compose, UDim2.fromScale(0.05, 0.285), UDim2.fromScale(0.9, 0.47))
	local withCap = text(compose, Theme.FACE.BOLD, 14, C.DIM, "WITH")
	withCap.Position = UDim2.fromScale(0.05, 0.77)
	withCap.Size = UDim2.fromScale(0.16, 0.05)
	local withVal = text(compose, Theme.FACE.BOLD, 16, C.INK, "")
	withVal.Position = UDim2.fromScale(0.21, 0.77)
	withVal.Size = UDim2.fromScale(0.74, 0.05)
	ui.with = withVal
	local send = frame(compose, "Send", C.ACCENT)
	send.AnchorPoint = Vector2.new(1, 0)
	send.Position = UDim2.fromScale(0.95, 0.855)
	send.Size = UDim2.fromScale(0.36, 0.1)
	corner(send, UDim.new(0.5, 0))
	local sendTxt = text(send, Theme.FACE.BOLD, 18, C.GOLD_INK, "SEND")
	sendTxt.Size = UDim2.fromScale(1, 1)
	sendTxt.TextXAlignment = Enum.TextXAlignment.Center
	ui.send, ui.sendTxt = send, sendTxt

	-- ── the post ───────────────────────────────────────────────────
	local post = frame(content, "Post")
	post.Size = UDim2.fromScale(1, 1)
	post.Visible = false
	ui.post = post
	byline(post, ui, "p")
	-- the caption, on its own line between the byline and the photo
	local body = text(post, Theme.FACE.BOLD, 22, C.INK, "")
	body.Name = "Caption"
	body.Position = UDim2.fromScale(0.05, 0.14)
	body.Size = UDim2.fromScale(0.9, 0.065)
	ui.body = body
	ui.pPhoto = photo(post, UDim2.fromScale(0.05, 0.225), UDim2.fromScale(0.9, 0.43))
	-- likes / comments: the NEWS feed's own engagement row (Phone:_engagement)
	local eng = frame(post, "Engagement")
	eng.Position = UDim2.fromScale(0.05, 0.675)
	eng.Size = UDim2.fromScale(0.9, 0.045)
	ui.eng = eng
	if type(phone._engagement) == "function" then
		phone:_engagement(eng, 0.00, "like", 0)
		phone:_engagement(eng, 0.34, "comment", 0)
		for _, h in ipairs(eng:GetChildren()) do
			local lbl = h:FindFirstChildOfClass("TextLabel")
			if h:IsA("GuiObject") and lbl then
				if h.Position.X.Scale < 0.1 then ui.likes = lbl else ui.comCount = lbl end
			end
		end
	end
	if not ui.likes or not ui.comCount then
		ui.likes = text(eng, Theme.FACE.NUM, 14, C.INK, "0")
		ui.likes.Size = UDim2.fromScale(0.3, 1)
		ui.comCount = text(eng, Theme.FACE.NUM, 14, C.INK, "0")
		ui.comCount.Position = UDim2.fromScale(0.34, 0)
		ui.comCount.Size = UDim2.fromScale(0.3, 1)
	end
	local rule = frame(post, "Rule", C.LINE)
	rule.Position = UDim2.fromScale(0.05, 0.735)
	rule.Size = UDim2.new(0.9, 0, 0, 1)
	-- the comments: a name (a label, DIM) and the comment (a value, white),
	-- two plain labels side by side. No RichText; see SAID_FACE.
	ui.comments, ui.comNames = {}, {}
	for i = 1, 3 do
		local row = frame(post, "Comment" .. i)
		row.Position = UDim2.fromScale(0.05, 0.755 + (i - 1) * 0.07)
		row.Size = UDim2.fromScale(0.9, 0.06)
		row.ClipsDescendants = true
		row.Visible = false
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.VerticalAlignment = Enum.VerticalAlignment.Center
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Padding = UDim.new(0.025, 0)
		lay.Parent = row
		local who = text(row, Theme.FACE.BOLD, 15, C.DIM, "")
		who.Name = "Who"
		who.TextTruncate = Enum.TextTruncate.None
		who.Size = UDim2.fromScale(0, 1)
		who.AutomaticSize = Enum.AutomaticSize.X
		who.LayoutOrder = 1
		local said = text(row, SAID_FACE, 16, C.INK, "")
		said.Name = "Said"
		said.TextTruncate = Enum.TextTruncate.None
		said.Size = UDim2.fromScale(0, 1)
		said.AutomaticSize = Enum.AutomaticSize.X
		said.LayoutOrder = 2
		ui.comments[i] = said
		ui.comNames[i] = who
		ui.comRows = ui.comRows or {}
		ui.comRows[i] = row
	end
	return ui
end

local function ensure(phone: any): any?
	if not phone or type(phone._appFrame) ~= "function" then return nil end
	local ui = built[phone]
	if ui and ui.root.Parent then return ui end
	ui = build(phone)
	built[phone] = ui
	return ui
end

local function finish(phone: any, ui: any, prev: any)
	ui.playing = false
	ui.prev = nil
	if phone.app == "FACEPLATE" then
		if not prev.open then phone:setOpen(false) end
		phone:_show(if prev.app == "FACEPLATE" then "HOME" else prev.app, true)
	end
end

-- The whole post, start to finish. `onDone` runs once, whichever way it ends.
function Faceplate.play(phone: any, p: any, onDone: (() -> ())?)
	local ui = ensure(phone)
	if not ui or type(p) ~= "table" then
		if onDone then onDone() end
		return false
	end
	-- what the phone was doing before (kept across a replay that cuts in)
	if not ui.playing or not ui.prev then
		ui.prev = { open = phone.open == true, app = phone.app or "HOME" }
	end
	local prev = ui.prev
	token += 1
	local mine = token
	local uid = math.floor(tonumber(p.userId) or 0)
	local img = if uid > 0 then ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(uid) else ""
	ui.cPhoto.Image, ui.pPhoto.Image = img, img
	local poster = tostring(p.poster or "the bear")
	local msg = tostring(p.text or "GRR MONDAYS")
	ui.cName.Text, ui.pName.Text = poster, poster
	ui.cSub.Text = tostring(p.handle or "")
	ui.pSub.Text = "Just now"
	ui.with.Text = tostring(p.display or "")
	ui.typed.Text = ""
	ui.body.Text = msg
	ui.likes.Text = "0"
	ui.comCount.Text = "0"
	for _, r in ipairs(ui.comRows) do r.Visible = false end
	ui.compose.Visible, ui.post.Visible = true, false
	ui.send.BackgroundColor3 = C.ACCENT
	ui.sendTxt.Text = "SEND"
	ui.playing = true
	ui.sent = false
	ui.sendSound, ui.postSound = false, false
	ui.startedAt = os.clock()
	phone:setOpen(true, "FACEPLATE")
	local hold = math.clamp(tonumber(p.hold) or 11, 6, 30)
	task.spawn(function()
		local live = function() return token == mine and ui.root.Parent ~= nil end
		task.wait(0.9)
		-- he types it, a letter at a time, with a caret
		local typing = sfx("FACEPLATE_TYPING", { looped = true })
		-- FAULT HUNT 2026-10-11: a character at a time (utf8), not a byte:
		-- a dash or curly quote in the post showed broken bytes mid-type
		-- 2026-10-14: utf8.codes gives (byte position, code point); this used
		-- the code point as the position ("position out of range" in Output)
		for at in utf8.codes(msg) do
			if not live() then break end
			local nextAt = utf8.offset(msg, 2, at) or (#msg + 1)
			ui.typed.Text = msg:sub(1, nextAt - 1) .. "|"
			task.wait(0.13)
		end
		if live() then ui.typed.Text = msg end
		if typing and SoundBank then SoundBank.stop(typing, 0.15) end
		task.wait(0.6)
		if not live() then return end
		-- SEND
		ui.sendSound = sfx("FACEPLATE_SEND") ~= nil
		ui.send.BackgroundColor3 = C.GOLD_DEEP
		ui.sendTxt.Text = "SENT"
		ui.sent = true
		task.wait(0.45)
		if not live() then return end
		ui.compose.Visible, ui.post.Visible = false, true
		ui.postedAt = os.clock()
		ui.postSound = sfx("GRR_POST") ~= nil
		-- the likes come in
		local want = math.max(math.floor(tonumber(p.likes) or 2400), 1)
		local t0 = os.clock()
		local coms = if type(p.comments) == "table" then p.comments else {}
		local nextCom, shown = t0 + 0.9, 0
		local names = { "jen from compliance", "the intern", "unknown" }
		while live() and os.clock() - t0 < hold - 4 do
			local a = math.clamp((os.clock() - t0) / 3.2, 0, 1)
			ui.likes.Text = tostring(math.floor(want * (1 - (1 - a) ^ 3)))
			if os.clock() >= nextCom and shown < math.min(#coms, #ui.comments) then
				shown += 1
				-- Two plain labels (name, comment) in faces whose spaces read:
				-- see SAID_FACE for why "who is this" drew as "whoisthis".
				ui.comNames[shown].Text = names[shown] or "someone"
				ui.comments[shown].Text = tostring(coms[shown])
				ui.comRows[shown].Visible = true
				ui.comCount.Text = tostring(shown)
				nextCom = os.clock() + 1.1
			end
			task.wait(0.05)
		end
		if live() then ui.likes.Text = tostring(want) end
		-- hold a moment on the finished post, then give the phone back
		local stopAt = ui.startedAt + hold
		while live() and os.clock() < stopAt do task.wait(0.1) end
		if not live() then return end
		finish(phone, ui, prev)
		if onDone then onDone() end
	end)
	ui.stopper = function()
		finish(phone, ui, prev)
		if onDone then onDone() end
	end
	return true
end

function Faceplate.stop(phone: any)
	local ui = phone and built[phone]
	if not ui or not ui.playing then return end
	token += 1
	local s = ui.stopper
	ui.stopper = nil
	if s then s() end
end

-- Probes: what the screen says right now, and whether it is on screen.
function Faceplate.state(phone: any): any
	local ui = phone and built[phone]
	if not ui then return { built = false } end
	local function lab(t: TextLabel): any
		return { text = t.Text, size = t.TextSize, bounds = t.TextBounds, box = t.AbsoluteSize, fits = t.TextFits }
	end
	return {
		built = true,
		playing = ui.playing == true,
		onScreen = phone.open == true and phone.app == "FACEPLATE" and ui.root.Visible,
		compose = ui.compose.Visible, post = ui.post.Visible, sent = ui.sent == true, sendSound = ui.sendSound == true, postSound = ui.postSound == true,
		headerColour = ui.header and ui.header.BackgroundColor3,
		photo = ui.pPhoto.Image, photoSize = ui.pPhoto.AbsoluteSize,
		typed = lab(ui.typed), body = lab(ui.body), likes = lab(ui.likes), with = lab(ui.with),
		poster = lab(ui.pName), comment1 = lab(ui.comments[1]), commenter1 = lab(ui.comNames[1]),
		richComments = ui.comments[1].RichText,
		photoTint = ui.pPhoto.ImageColor3,
		splats = #ui.pPhoto:GetChildren(),
		-- every text on the post as drawn (P1 measuring: size, fit, overlap)
		layout = (function()
			local out = {}
			for _, d in ipairs(ui.post:GetDescendants()) do
				if d:IsA("TextLabel") and d.Visible and d.Text ~= "" then
					table.insert(out, { name = d:GetFullName():match("Post%.(.*)$") or d.Name, text = d.Text,
						pos = d.AbsolutePosition, size = d.AbsoluteSize, bounds = d.TextBounds, fits = d.TextFits })
				end
			end
			return out
		end)(),
		photoRect = { pos = ui.pPhoto.AbsolutePosition, size = ui.pPhoto.AbsoluteSize },
	}
end

return Faceplate
