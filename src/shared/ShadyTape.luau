--!strict
--[[
	ShadyTape — the three small dishonesties of the unlisted tickers
	(BLDG, NRML: the `shady` rows of Config.ASSETS). 2026-10-04.

	The brief (ISSUES.md "Shady stocks — spec", items 4-6) asked for three
	things the honest ten never do. Each is a pure function here, so the
	server, the client and the tests all mean the same thing by it:

	  1. THE LIST SPARKLINE LIES A LITTLE. `lie(series, shade)` returns the
	     line the phone's MARKET list draws for a shady ticker: smoothed, its
	     dips filled in part-way, and tilted so the minute looks like it went
	     better than it did. The LAST point is always the real price — the dot
	     sits on the number printed beside it — and the price and % in that row
	     stay honest. Only the line lies, and never by much: never enough to
	     be sure.

	  2. A ONE-BAR GAP IN THE CANDLES. The server (Services/Market) flags a
	     closed candle `gap = true` now and then. THE CANDLE KEEPS ITS SLOT AND
	     ITS REAL OHLC. That is the whole design: every surface assumes a
	     continuous series (MarketStore, the overlay's SMA, the desk monitors'
	     index arithmetic), so a hole made by REMOVING a bar would shift every
	     candle after it and hand the average a nil. Instead the bar is still
	     there and simply not drawn: the chart shows an empty slot, the SMA
	     reads straight through it, nothing moves. `isGap(c)` is the one test.

	  3. [SOURCE WITHHELD]. `namesShady(text, effects)` says whether a headline
	     names a shady ticker (by id, by full name, or by moving one). News
	     swaps the source on every such post before it is decided, so the
	     feed, the TV, the toilet paper and the Insider Tip all carry it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ShadyTape = {}

local SH: any = (Config :: any).SHADY or {}

ShadyTape.WITHHELD = (typeof(SH.WITHHELD) == "string" and SH.WITHHELD) or "[SOURCE WITHHELD]"
ShadyTape.WITHHELD_ID = "WITHHELD"

-- ── which tickers ────────────────────────────────────────────────────
function ShadyTape.shadeOf(i: number): number?
	local a = Config.ASSETS[i]
	return a and tonumber((a :: any).shady) or nil
end

function ShadyTape.shadeOfId(id: string): number?
	for _, a in ipairs(Config.ASSETS) do
		if a.id == id then return tonumber((a :: any).shady) end
	end
	return nil
end

-- ── 1. the lie ───────────────────────────────────────────────────────
-- Per shade: SMOOTH is the moving-average radius and BLEND how far each point
-- is moved toward it; ROSY how much of each dip below the first-to-last chord
-- is filled in; TILT how far (a fraction of the real range) the start is
-- lowered so the line climbs more than it did; MAX the most any one point may
-- be moved, as a fraction of the range (the "a little").
local DEFAULT_LIE = {
	[1] = { SMOOTH = 1, BLEND = 0.5, ROSY = 0.20, TILT = 0.05, MAX = 0.25 },
	[2] = { SMOOTH = 2, BLEND = 0.6, ROSY = 0.30, TILT = 0.08, MAX = 0.25 },
}

local function lieCfg(shade: number): any
	local rows = SH.LIE
	local row = (typeof(rows) == "table" and rows[shade]) or DEFAULT_LIE[shade] or DEFAULT_LIE[2]
	return row
end

--[[
	The line a list sparkline should draw. `shade` nil (an honest ticker)
	returns the SAME table, untouched. Otherwise a new table, same length,
	last point exactly the real last point.
]]
function ShadyTape.lie(series: { number }, shade: number?): { number }
	local n = #series
	if not shade or n < 3 then return series end
	local cfg = lieCfg(shade)
	local r = math.max(0, math.floor(tonumber(cfg.SMOOTH) or 1))
	local blend = math.clamp(tonumber(cfg.BLEND) or 0.5, 0, 1)
	local rosy = math.clamp(tonumber(cfg.ROSY) or 0.2, 0, 1)
	local tilt = math.max(tonumber(cfg.TILT) or 0.05, 0)
	local maxLie = math.max(tonumber(cfg.MAX) or 0.25, 0)

	local lo, hi = math.huge, -math.huge
	for _, v in ipairs(series) do
		if v < lo then lo = v end
		if v > hi then hi = v end
	end
	local span = hi - lo

	-- smoother: each point moved part-way to a centred moving average (the
	-- window shrinking at the ends)
	local out = table.create(n, 0) :: { number }
	for k = 1, n do
		local a, b = math.max(1, k - r), math.min(n, k + r)
		local sum = 0
		for m = a, b do sum += series[m] end
		out[k] = series[k] + (sum / (b - a + 1) - series[k]) * blend
	end

	-- rosier: dips below the first-to-last chord are partly filled, and the
	-- start is lowered, so the minute always reads better than it went
	local first, last = series[1], series[n]
	out[1] = first
	local cap = maxLie * span
	for k = 1, n do
		local f = (k - 1) / (n - 1)
		local chord = first + (last - first) * f
		if out[k] < chord then
			out[k] += (chord - out[k]) * rosy
		end
		out[k] -= (1 - f) * tilt * span
		-- and never by much
		out[k] = math.clamp(out[k], series[k] - cap, series[k] + cap)
	end
	-- it ends where the price really is
	out[n] = last
	return out
end

-- ── 2. the gap ───────────────────────────────────────────────────────
function ShadyTape.isGap(c: any): boolean
	return type(c) == "table" and c.gap == true
end

-- Chance per closed candle that a shady ticker's bar goes missing.
local DEFAULT_GAP = { [1] = 0.012, [2] = 0.025 }
function ShadyTape.gapChance(shade: number?): number
	if not shade then return 0 end
	local rows = SH.GAP_CHANCE
	local v = (typeof(rows) == "table" and tonumber(rows[shade])) or DEFAULT_GAP[shade] or 0
	return math.clamp(v, 0, 0.5)
end

-- ── 3. the wire ──────────────────────────────────────────────────────
-- Every way a headline can name a shady ticker: its id as a word, its full
-- name, its name without a trailing "Ltd". Built once.
local NAMES: { { id: string, words: { string } } } = {}
for _, a in ipairs(Config.ASSETS) do
	if (a :: any).shady then
		local full = string.upper(tostring(a.name))
		local short = full:gsub("%s+LTD%.?$", "")
		table.insert(NAMES, { id = a.id, words = { full, short } })
	end
end

local function escape(s: string): string
	return (s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end

--[[
	Does this headline name a shady ticker? Returns the first one found, or
	nil. Checks the effects table first (a headline that MOVES one names it,
	whatever its words say), then the text.
]]
function ShadyTape.namesShady(text: string?, effects: { [string]: number }?): string?
	if type(effects) == "table" then
		for id in pairs(effects) do
			if typeof(id) == "string" and ShadyTape.shadeOfId(id) then return id end
		end
	end
	if type(text) ~= "string" then return nil end
	local up = string.upper(text)
	for _, e in ipairs(NAMES) do
		if up:find("%f[%w]" .. escape(string.upper(e.id)) .. "%f[%W]") then return e.id end
		for _, w in ipairs(e.words) do
			if w ~= "" and up:find(w, 1, true) then return e.id end
		end
	end
	return nil
end

return ShadyTape
