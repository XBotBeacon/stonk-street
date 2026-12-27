--!strict
--[[
	LiquidationRules — OCT6 F1 (the owner's 2026-10-06 playtest): "we need a
	more concise system on when they pop up and when you actually get dragged
	to the elevator." Which liquidation beat a liquidation gets, as one pure
	function: no Roblox, no clock of its own, so the Bodies suite and lune
	(tools/liquidation_check.luau) check the very code Services/Bodies runs.

	    LiquidationRules.decide(input, cfg) -> (tier, why)
	        tier  "none" | "small" | "big" | "drag"
	        input = {
	            loss        dollars lost on this close (>= 0)
	            bankAfter   the Bank right after the close (nil = unknown:
	                        the share rules cannot fire, leverage still can)
	            leverage    the position's leverage (nil = unknown)
	            now         seconds (any clock, the same one as lastBeatAt)
	            lastBeatAt  when this player's last beat started (nil = never)
	            worstToday  the biggest liquidation loss of theirs today BEFORE
	                        this one (0 = none)
	            draggedToday  drags they have had today
	            busy        a camera beat / staging that holds them (string) or nil
	            force       a tier to use regardless (the dev panel, tests)
	        }
	        cfg = Config.BODIES.LIQUIDATION

	THE RULES (in this order)
	  1. force          -> that tier
	  2. busy           -> none   (never during another camera beat)
	  3. cooldown       -> none   (never twice inside COOLDOWN s for one player)
	  4. not BIG        -> small  (limp on the spot, up again)
	     BIG = loss >= BIG_MIN_LOSS and (share >= BIG_SHARE or lev >= BIG_LEVERAGE)
	     share = loss / (bankAfter + loss): of the Bank it came out of
	  5. DRAG when BIG and (share >= DRAG_SHARE or lev >= DRAG_LEVERAGE)
	     and loss >= worstToday (the worst of their day so far)
	     and draggedToday < DRAG_PER_DAY  -> drag
	  6. otherwise      -> big    (bullet time, limp on the spot, up again)
]]

local LiquidationRules = {}

local function num(v: any, d: number): number
	local n = tonumber(v)
	if n == nil or n ~= n then return d end
	return n
end

function LiquidationRules.share(loss: number, bankAfter: number?): number
	if bankAfter == nil then return 0 end
	local before = math.max(num(bankAfter, 0), 0) + math.max(loss, 0)
	if before <= 0 then return 0 end
	return math.max(loss, 0) / before
end

function LiquidationRules.decide(input: any, cfg: any): (string, string)
	local c = cfg or {}
	local i = input or {}
	if i.force == "none" or i.force == "small" or i.force == "big" or i.force == "drag" then
		return i.force, "forced"
	end
	if i.busy then return "none", "camera beat: " .. tostring(i.busy) end
	local now = num(i.now, 0)
	if i.lastBeatAt ~= nil and now - num(i.lastBeatAt, -math.huge) < num(c.COOLDOWN, 60) then
		return "none", ("cooldown (%ds since the last)"):format(math.floor(now - num(i.lastBeatAt, 0)))
	end
	local loss = math.max(num(i.loss, 0), 0)
	local lev = num(i.leverage, 0)
	local share = LiquidationRules.share(loss, if i.bankAfter == nil then nil else num(i.bankAfter, 0))
	local big = loss >= num(c.BIG_MIN_LOSS, 500)
		and (share >= num(c.BIG_SHARE, 0.08) or lev >= num(c.BIG_LEVERAGE, 25))
	if not big then
		return "small", ("small: $%d, %.1f%% of the Bank, x%d"):format(math.floor(loss), share * 100, lev)
	end
	local dragWorthy = share >= num(c.DRAG_SHARE, 0.2) or lev >= num(c.DRAG_LEVERAGE, 100)
	local worst = loss >= num(i.worstToday, 0)
	local room = num(i.draggedToday, 0) < num(c.DRAG_PER_DAY, 1)
	if dragWorthy and worst and room then
		return "drag", ("drag: $%d, %.1f%% of the Bank, x%d, their worst today"):format(math.floor(loss), share * 100, lev)
	end
	local because = if not dragWorthy then "not big enough to drag"
		elseif not worst then "not their worst today"
		else "already dragged today"
	return "big", ("big: $%d, %.1f%% of the Bank, x%d (%s)"):format(math.floor(loss), share * 100, lev, because)
end

return LiquidationRules
