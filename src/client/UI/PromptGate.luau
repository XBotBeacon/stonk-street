--!strict
--[[
	PromptGate (PRELIVE, 2026-10-22) — the ONE switch for
	ProximityPromptService.Enabled on this client.

	Four owners used to save and restore the switch themselves: the menu
	(Menu:_setWorldUIVisible), THE SHOWROOM card (Showroom.client), the
	vending panel (UI/VendingPanel) and the paycheck (UI/Payday). Each
	remembered "what it was" when it switched prompts off and put that back
	when it closed, so an out-of-order close (the showroom card timing out
	under an open paycheck, say) restored a stale OFF and left EVERY prompt
	dead until a teleport or a rejoin.

	Now each owner holds a key. Prompts are on while no key is held, off
	while any is. Nothing is remembered, so no order of closes can leave
	them off.

	  PromptGate.hold(key)            prompts off (idempotent per key)
	  PromptGate.release(key, delay?) let go; with `delay` (s) the key is
	                                  dropped a beat later, so the press that
	                                  closed a card does not fire the prompt
	                                  under it. A hold of the same key before
	                                  then cancels the pending release.
	  PromptGate.isHeld(key) / PromptGate.keys()   readouts (tests, probes)
]]

local ProximityPromptService = game:GetService("ProximityPromptService")

local PromptGate = {}

local held: { [string]: boolean } = {}
local token: { [string]: number } = {}

local function apply()
	local on = next(held) == nil
	pcall(function()
		if ProximityPromptService.Enabled ~= on then
			ProximityPromptService.Enabled = on
		end
	end)
end

function PromptGate.hold(key: string)
	token[key] = (token[key] or 0) + 1 -- cancels a pending delayed release
	held[key] = true
	apply()
end

function PromptGate.release(key: string, delay: number?)
	token[key] = (token[key] or 0) + 1
	local mine = token[key]
	if delay and delay > 0 then
		task.delay(delay, function()
			if token[key] ~= mine then return end
			held[key] = nil
			apply()
		end)
	else
		held[key] = nil
		apply()
	end
end

function PromptGate.isHeld(key: string): boolean
	return held[key] == true
end

function PromptGate.keys(): { string }
	local out = {}
	for k in pairs(held) do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

return PromptGate
