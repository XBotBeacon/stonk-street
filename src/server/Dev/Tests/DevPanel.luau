--!nonstrict
--[[
	DevPanel (2026-10-05) — the PLAYTEST tab, the owner's checklist.

	Every PLAYTEST row is an alias of an action registered somewhere else
	(DevPanel's own groups, or Mechanics / Passes / Main's late blocks).
	A row whose target is missing silently vanishes from the tab, so this
	checks the list itself: every row resolves to a registered id, the
	tab is first on the rail, the list hands back one PLAYTEST row per entry
	carrying its target's gates, and no row is blocked for any reason but
	needing a run / TRADING. Read-only: nothing is run.
]]

return {
	suite = "DevPanel",
	order = 90,
	tests = {
		{
			name = "every PLAYTEST row resolves to a registered action",
			run = function(t)
				local dp = t.needService("devPanel")
				local list = dp.PLAYTEST_LIST
				t.assert(typeof(list) == "table" and #list > 0, "DevPanel.PLAYTEST_LIST is missing")
				local missing = {}
				for i, n in ipairs(list) do
					t.assert(typeof(n) == "table", ("row %d is not a row (a leftover marker?)"):format(i))
					if not dp:_newTarget(i) then
						table.insert(missing, ("%s / %s -> %s"):format(n[1], n[2], table.concat(n[4], " | ")))
					end
				end
				t.assert(#missing == 0, "unresolved: " .. table.concat(missing, "; "))
				t.log(("%d rows, all resolve"):format(#list))
			end,
		},
		{
			name = "the PLAYTEST tab is first and lists every row, unblocked",
			run = function(t)
				local dp = t.needService("devPanel")
				local list = dp.PLAYTEST_LIST
				local res = dp:_list()
				t.eq(res.groups[1], "PLAYTEST", "first tab")
				t.assert(not table.find(res.groups, "NEW"), "the old NEW tab is still on the rail")
				local rows, blocked = 0, {}
				for _, a in ipairs(res.actions) do
					if a.group == "PLAYTEST" then
						rows += 1
						t.assert(a.wrap == true, a.label .. ": not marked to wrap")
						t.assert(typeof(a.sub) == "string" and #a.sub > 0, a.label .. ": no what-to-look-for line")
						if not a.allowed then table.insert(blocked, a.label .. " (" .. tostring(a.why) .. ")") end
					end
				end
				t.eq(rows, #list, "PLAYTEST rows listed")
				t.assert(#blocked == 0, "blocked: " .. table.concat(blocked, "; "))
			end,
		},
		{
			-- PRELIVE (2026-10-22): MIN_RANK 254 let every group admin in live
			name = "PRELIVE 3. the live dev panel is owner-only: rank 254 is refused, 255 and the owner's user id pass",
			run = function(t)
				local DevGate = require(game:GetService("ServerScriptService").Server.Services.DevGate)
				local DEV = t.Config.DEV
				t.assert((tonumber(DEV.MIN_RANK) or 0) >= 255, "Config.DEV.MIN_RANK is " .. tostring(DEV.MIN_RANK))
				t.eq(DevGate.rankAllowed(254), false, "a group admin (254)")
				t.eq(DevGate.rankAllowed(1), false, "a member (1)")
				t.eq(DevGate.rankAllowed(nil), false, "no rank (the group call failed)")
				t.eq(DevGate.rankAllowed(255), true, "the group owner (255)")
				t.eq(#DEV.USER_IDS, 1, "USER_IDS lists someone besides the owner")
				-- even a config typo below 255 cannot reopen it to admins
				local was = DEV.MIN_RANK
				DEV.MIN_RANK = 200
				local ok254 = DevGate.rankAllowed(254)
				DEV.MIN_RANK = was
				t.eq(ok254, false, "MIN_RANK = 200 let rank 254 in")
				-- Studio keeps everyone in (unchanged)
				local dp = t.needService("devPanel")
				local someone = game:GetService("Players"):GetPlayers()[1]
				if t.studio and someone then
					local ok, how = dp:_authorised(someone)
					t.eq(ok, true, "Studio refused: " .. tostring(how))
				end
			end,
		},
	},
}
