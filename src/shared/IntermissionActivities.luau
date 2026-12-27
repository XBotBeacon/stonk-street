--!strict
--[[
	IntermissionActivities — GOLF v2 (2026-10-21; docs/MINIGOLF_V2_2026-10-21.md §7).

	The owner: "we could add other sports later". THE BACK NINE is the first
	thing on the floor that exists only BETWEEN trading days; this is the one
	place that says which phases count as "between", and the list of the
	things that use them, so a second sport plugs in without touching golf.

	  IntermissionActivities.WINDOW            the default open phases
	  IntermissionActivities.register(def)     def = {
	        id      = "GOLF",                  -- unique, UPPER
	        name    = "THE BACK NINE",         -- what players read
	        phases  = { LOBBY = true, ... }?,  -- its own window (default WINDOW)
	        onPhase = function(phase, payload, open)?   -- called by notify
	    }  -> def (registering the same id again replaces it)
	  IntermissionActivities.isOpen(id, phase) -> boolean
	  IntermissionActivities.list()            -> { def } in registration order
	  IntermissionActivities.notify(phase, payload)
	        Main calls this from a Round phase listener. Every activity with an
	        onPhase hears (phase, payload, open). Golf registers WITHOUT one:
	        Interactables already drives Golf:onPhase, and nothing is told twice.

	PAPER TOSS (2026-10-22) is the second: Services/PaperToss registers
	{ id = "TOSS", name = "PAPER TOSS", onPhase = ... } and builds or clears
	its set piece on `open` (docs/PAPER_TOSS_2026-10-22.md). The recipe:
	a server service that builds its set
	piece when `open` turns true and clears it when false (the Golf pattern:
	build on open, park on close, no physics left), registered here with an
	onPhase. The phase window, the copy and the "course is closed" rules then
	match golf's without a word of golf in them.

	Pure: no Roblox APIs, so lune can load it.
]]

local IntermissionActivities = {}

IntermissionActivities.WINDOW = { LOBBY = true, DEBRIEF = true, SHOP = true, PREP = true }

export type Def = {
	id: string,
	name: string?,
	phases: { [string]: boolean }?,
	onPhase: ((string, any, boolean) -> ())?,
}

local defs: { Def } = {}

function IntermissionActivities.register(def: Def): Def
	assert(type(def) == "table" and type(def.id) == "string" and def.id ~= "", "an activity needs an id")
	for k, d in ipairs(defs) do
		if d.id == def.id then
			defs[k] = def
			return def
		end
	end
	table.insert(defs, def)
	return def
end

function IntermissionActivities.get(id: string): Def?
	for _, d in ipairs(defs) do
		if d.id == id then return d end
	end
	return nil
end

function IntermissionActivities.list(): { Def }
	return table.clone(defs)
end

function IntermissionActivities.isOpen(id: string, phase: string?): boolean
	local d = IntermissionActivities.get(id)
	local w = (d and d.phases) or IntermissionActivities.WINDOW
	return w[phase or "LOBBY"] == true
end

function IntermissionActivities.notify(phase: string, payload: any?)
	for _, d in ipairs(defs) do
		local fn = d.onPhase
		if fn then
			local ok, err = pcall(fn, phase, payload, IntermissionActivities.isOpen(d.id, phase))
			if not ok then warn("[IntermissionActivities] " .. d.id .. ": " .. tostring(err)) end
		end
	end
end

-- tests: forget everything
function IntermissionActivities._reset()
	table.clear(defs)
end

return IntermissionActivities
