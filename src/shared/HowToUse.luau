--!strict
--[[
	HowToUse — OCT6 F5 (2026-10-06). What a thing you bought does, and
	where you use it. Pure: reads Config.HOW_TO_USE (ConfigLate, the OCT6 F5
	block) and returns plain tables; draws nothing.

	    HowToUse.forSku("PASS_FLOOR_BOSS")   -> { cap, text, steps?, action? }
	    HowToUse.forItem("FERN")             -> the same, from the item's slot
	    HowToUse.card("PASS_WARDROBE")       -> { kicker, title, steps, action? } or nil
	    HowToUse.card("FERN")                   (a sku or a cosmetic id)

	Readers: UI/Menu (the strip along the bottom of every shop card),
	UI/HowToCard (the HOW TO USE card after a purchase or a grant),
	client/HowToUse.client and MenuController (who shows the card).

	Every function takes an optional Config, so tools/howtouse_check.luau
	can run it under lune with a fake one.
]]

local HowToUse = {}

HowToUse.LINE_MAX = 36   -- characters a card strip's `text` may hold (one line)

local cached: any = nil
local function cfgOf(cfg: any?): any
	if cfg then return cfg end
	if cached then return cached end
	local ok, c = pcall(function()
		return require((script :: any).Parent:WaitForChild("Config"))
	end)
	cached = if ok then c else {}
	return cached
end

local function htu(cfg: any): any
	return (typeof(cfg) == "table" and typeof(cfg.HOW_TO_USE) == "table") and cfg.HOW_TO_USE or {}
end

local function fill(cfg: any, s: any): string
	local text = tostring(s or "")
	local key = (typeof(cfg.STUNTS) == "table" and typeof(cfg.STUNTS.KEY) == "string") and cfg.STUNTS.KEY or "G"
	return (string.gsub(text, "{stunt}", key))
end

local function shape(cfg: any, row: any): any?
	if typeof(row) ~= "table" then return nil end
	local steps: { string }? = nil
	if typeof(row.steps) == "table" and #row.steps > 0 then
		local list = {}
		for _, s in ipairs(row.steps) do table.insert(list, fill(cfg, s)) end
		steps = list
	end
	return {
		cap = fill(cfg, row.cap or "USE"),
		text = fill(cfg, row.text),
		steps = steps,
		action = if typeof(row.action) == "string" then row.action else nil,
	}
end

-- A cosmetic by id: Cash (Config.COSMETICS) or a pass suit (Config.PASS_COSMETICS).
function HowToUse.item(id: any, cfg: any?): any?
	local c = cfgOf(cfg)
	if typeof(id) ~= "string" then return nil end
	for _, list in ipairs({ c.COSMETICS, c.PASS_COSMETICS }) do
		if typeof(list) == "table" then
			for _, it in ipairs(list) do
				if it.id == id then return it end
			end
		end
	end
	return nil
end

function HowToUse.forSku(sku: any, cfg: any?): any?
	local c = cfgOf(cfg)
	local rows = htu(c).SKU
	if typeof(rows) ~= "table" or typeof(sku) ~= "string" then return nil end
	return shape(c, rows[sku])
end

function HowToUse.forItem(id: any, cfg: any?): any?
	local c = cfgOf(cfg)
	local h = htu(c)
	if typeof(id) ~= "string" then return nil end
	if typeof(h.ITEM) == "table" and h.ITEM[id] then return shape(c, h.ITEM[id]) end
	local it = HowToUse.item(id, c)
	if not it or typeof(h.SLOT) ~= "table" then return nil end
	return shape(c, h.SLOT[tostring(it.kind)])
end

-- The HOW TO USE card for a sku or a cosmetic id. nil: no card (no steps).
function HowToUse.card(key: any, cfg: any?): any?
	local c = cfgOf(cfg)
	if typeof(key) ~= "string" then return nil end
	local row: any = nil
	local how = HowToUse.forSku(key, c)
	if how then
		if typeof(c.robuxBySku) == "function" then row = c.robuxBySku(key) end
	else
		how = HowToUse.forItem(key, c)
		row = HowToUse.item(key, c)
	end
	if not how or not how.steps then return nil end
	return {
		kicker = tostring(htu(c).KICKER or "HOW TO USE"),
		title = tostring(row and row.name or key),
		steps = how.steps,
		action = how.action,
		key = key,
	}
end

return HowToUse
