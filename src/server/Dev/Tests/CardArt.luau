--!nonstrict
--[[
	CardArt — the card-art audit (2026-10-10).

	What the audit found, kept found:
	  * nine stunt / Robux cards had nothing to photograph (a drawn stand-in)
	  * THE ENTOURAGE's photo was a bodyguard 860 studs wide: its rig was
	    never solved before ItemArt stripped the joints (ItemArt.assemble)

	  * every stunt, wrist / neck / waist piece and Robux row has art: an
	    image, a Marketplace thumbnail, or a model in ReplicatedStorage.BS_ItemArt
	  * no card model is bigger than a set piece (a scattered rig is hundreds
	    of studs; the biggest real one, the rental, is ~18)

	The photos themselves are 3D in a ViewportFrame and cannot be measured
	from here; assets/preview/ART_*_card.png are the authored renders.

	    hook:Invoke("tests", "start", "CardArt")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MAX_STUDS = 25

local function art(C, folder, id: string): string?
	local alias = (C.ITEM_ART_ALIAS or {})[id]
	local src = alias or id
	local img = (C.ITEM_ART or {})[src]
	if typeof(img) == "string" and #img > 0 then return "image" end
	if folder:FindFirstChild(src) then return "model" end
	return nil
end

local function waitFolder(t)
	local f
	t.waitFor(function()
		f = ReplicatedStorage:FindFirstChild("BS_ItemArt")
		return f ~= nil
	end, 20, "BS_ItemArt was never published")
	return f
end

return {
	suite = "CardArt",
	order = 97,
	tests = {
		{
			name = "every stunt, LARP piece and Robux row has a card photo",
			run = function(t)
				local C = t.Config
				local f = waitFolder(t)
				local missing = {}
				-- SetPieces rigs (the entourage) arrive a little after boot
				local function sweep(): boolean
					missing = {}
					for _, it in ipairs(C.COSMETICS) do
						local k = it.kind
						if (k == "stunt" or k == "wrist" or k == "neck" or k == "waist") and not it.asset
							and not art(C, f, it.id) then
							table.insert(missing, it.id)
						end
					end
					for _, r in ipairs(C.ROBUX) do
						if not art(C, f, r.sku) then table.insert(missing, r.sku) end
					end
					return #missing == 0
				end
				local t0 = os.clock()
				while not sweep() and os.clock() - t0 < 30 do t.wait(1) end
				t.assert(#missing == 0, "no card art for: " .. table.concat(missing, ", "))
			end,
		},
		{
			name = "no card model is scattered (every one fits in " .. MAX_STUDS .. " studs)",
			run = function(t)
				local f = waitFolder(t)
				t.wait(3)
				local n = 0
				for _, m in ipairs(f:GetChildren()) do
					if m:IsA("Model") and m:FindFirstChildWhichIsA("BasePart", true) then
						local _, size = m:GetBoundingBox()
						local big = math.max(size.X, size.Y, size.Z)
						t.assert(big <= MAX_STUDS, ("%s's card model is %.0f studs across (%s)"):format(
							m.Name, big, tostring(m:GetAttribute("BSArtFrom"))))
						n += 1
					end
				end
				t.log(("%d card models, all within %d studs"):format(n, MAX_STUDS))
			end,
		},
	},
}
