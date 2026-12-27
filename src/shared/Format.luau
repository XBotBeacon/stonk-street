--!strict
--[[
	Format — every number the player reads passes through here.

	One module so that money looks the same on the terminal, the quota board,
	the debrief and the shop. Formatting drift is the fastest way to make a UI
	feel like it was built by four different people, which it was.

	Rule from docs/DESIGN_SYSTEM.md §3: changing numbers render in a monospace
	font. These functions keep digit counts stable where they can so the text
	does not jitter as values tick.
]]

local Format = {}

-- 1234567 -> "1,234,567". Negatives keep the sign outside the grouping.
function Format.comma(n: number): string
	local neg = n < 0
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	out = out:gsub("^,", "")
	return (neg and "-" or "") .. out
end

-- Full precision with a currency mark: "$1,234,567"
function Format.money(n: number): string
	local neg = n < 0
	return (neg and "-$" or "$") .. Format.comma(math.abs(n))
end

-- Compact, for places with no room: 1_250_000 -> "$1.25M"
-- Thresholds are chosen so the string never exceeds 7 characters.
function Format.moneyShort(n: number): string
	local neg = n < 0
	local a = math.abs(n)
	local s
	if a >= 1e9 then
		s = ("%.2fB"):format(a / 1e9)
	elseif a >= 1e6 then
		s = ("%.2fM"):format(a / 1e6)
	elseif a >= 10_000 then
		s = ("%.0fK"):format(a / 1e3)
	elseif a >= 1_000 then
		s = ("%.1fK"):format(a / 1e3)
	else
		s = ("%d"):format(a)
	end
	return (neg and "-$" or "$") .. s
end

-- Signed money, for PnL, where the "+" carries as much meaning as the digits.
function Format.pnl(n: number): string
	if n >= 0 then
		return "+" .. Format.money(n)
	end
	return "-" .. Format.money(math.abs(n))
end

-- A price. Cheap assets need cents, expensive ones do not — but an asset must
-- keep the SAME precision all run or the column jitters, so precision is
-- chosen from the price band, not the live value.
function Format.price(p: number): string
	-- Two decimals for anything priced like a share, four for anything priced
	-- like a coin. The cut is at 1.00, not 10.00: AERO trades near $6 and
	-- rendering it as "6.1200" reads as a rounding bug, while DOGZ near $0.42
	-- genuinely needs the extra digits to show a move at all.
	if p >= 1 then
		return ("%.2f"):format(p)
	end
	return ("%.4f"):format(p)
end

-- 0.0194 -> "+1.94%". Matches reference frame 05.
function Format.pct(frac: number, places: number?): string
	local d = places or 2
	local sign = frac >= 0 and "+" or "-"
	return ("%s%." .. d .. "f%%"):format(sign, math.abs(frac) * 100)
end

-- 92 -> "1:32". Always mm:ss, always two-digit seconds.
function Format.clock(seconds: number): string
	local s = math.max(math.floor(seconds + 0.5), 0)
	return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

-- "x100" — the leverage badge.
function Format.leverage(mult: number): string
	return "x" .. tostring(math.floor(mult))
end

-- Ordinal day label used by PREP and the debrief.
function Format.day(n: number): string
	return ("DAY %d"):format(n)
end

--[[
	Which of the three meaning-colours a number deserves. Returns "up", "down"
	or "flat" so callers pull from Config.UI rather than inventing a shade.
	`epsilon` exists so a price resting at exactly its open reads as flat
	instead of flickering green/red on floating-point noise.
]]
function Format.direction(delta: number, epsilon: number?): string
	local e = epsilon or 1e-9
	if delta > e then return "up" end
	if delta < -e then return "down" end
	return "flat"
end

return Format
