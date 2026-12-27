--!nonstrict
--[[
	Bail — the arrest pipeline end to end, on a teammate who is not there.

	"Ghost" is a username nobody in the server has, so ArrestStaging plays
	the ding and the doors and then cleans itself up without moving anybody:
	the arrest is pure in-run state (Heat's meter and cell, one Bank seizure)
	and never touches a profile. The payer is the real player's username if
	there is one, else "Tester" — Heat keys the ledger on the name string.

	What is measured, to the dollar: the seizure at the cuff beat is exactly
	JAIL_CASH_PENALTY of the Bank; the price in the snapshot is exactly
	BAIL_BASE scaled by the day; posting bail debits exactly that price,
	attributed to the payer; and the cell is empty afterwards. Plus the three
	refusals the HUD card relies on the server for.
]]

local function payerName(t)
	local p = t.player()
	return p and p.Name or "Tester"
end

-- Let every scheduled beat land before the test ends, so a "jail" beat from
-- this test can never fire into the next one's run.
local function drainArrest(t, heat)
	t.cleanup(function()
		local deadline = os.clock() + 9
		while heat._arresting and os.clock() < deadline do task.wait(0.1) end
		local arrest = t.svc.arrest
		while arrest and arrest.isActive and arrest:isActive() and os.clock() < deadline do task.wait(0.1) end
	end)
end

local function arrestGhost(t, heat)
	heat:_arrest("Ghost")
	return t.waitFor(function()
		local s = heat:snapshot()
		for _, c in ipairs(s.custody) do
			if c.name == "Ghost" then return s end
		end
		return nil
	end, 10, "Ghost never reached custody (the jail beat is at 6.2s)")
end

return {
	suite = "Bail",
	order = 50,
	tests = {
		{
			name = "an arrest seizes the Bank, prices bail, and bail clears the cell for exactly that",
			run = function(t)
				local heat = t.needService("heat")
				local bank, round = t.svc.bank, t.svc.round
				local C = t.Config
				t.startRun()
				drainArrest(t, heat)
				local payer = payerName(t)
				t.eq(#heat:snapshot().custody, 0, "custody at the start of a run")

				local b0 = bank:balance()
				local snap = arrestGhost(t, heat)
				t.eq(bank:balance(), b0 - math.floor(b0 * C.JAIL_CASH_PENALTY), "Bank after the cuff beat's seizure")
				t.eq(heat.value, 0, "the investigation closes with the arrest (meter reset)")
				t.eq(heat:isJailed("Ghost"), true, "isJailed(Ghost)")

				local want = math.floor(C.BAIL_BASE * (1 + C.BAIL_DAY_SCALE * math.max(round.day - 1, 0)))
				t.eq(snap.bailPrice, want, "snapshot bailPrice on day " .. round.day)
				t.assert(snap.bailPrice > 0, "bail is free")
				local entry = snap.custody[1]
				t.near(entry.secondsLeft, C.JAIL_DURATION, 1, "secondsLeft on the card")

				-- the refusals the card leaves to the server
				local okSelf, whySelf = heat:bail("Ghost", "Ghost")
				t.eq(okSelf, false, "self-bail")
				t.assert(tostring(whySelf):find("own bail", 1, true), "self-bail refusal: " .. t.fmt(whySelf))
				local okStale, whyStale = heat:bail(payer, "Nobody")
				t.eq(okStale, false, "bail for somebody not in custody")
				t.assert(tostring(whyStale):find("not in custody", 1, true), "stale-target refusal: " .. t.fmt(whyStale))

				local b1 = bank:balance()
				local ok, msg = heat:bail(payer, "Ghost")
				t.assert(ok, "bail refused: " .. t.fmt(msg))
				t.eq(bank:balance(), b1 - snap.bailPrice, "Bank after posting bail")
				local last = bank:history(1)[1]
				t.eq(last and last.amount, -snap.bailPrice, "ledger amount")
				t.eq(last and last.who, payer, "the ledger names the payer")
				t.eq(#heat:snapshot().custody, 0, "custody after bail")
				t.eq(heat:isJailed("Ghost"), false, "isJailed after bail")

				local okNone, whyNone = heat:bail(payer)
				t.eq(okNone, false, "bail with nobody inside")
				t.eq(whyNone, "Nobody is in custody.", "empty-cell refusal")
			end,
		},
		{
			name = "bail the firm cannot cover is refused and the teammate stays in",
			run = function(t)
				local heat = t.needService("heat")
				local bank = t.svc.bank
				t.startRun()
				drainArrest(t, heat)
				local snap = arrestGhost(t, heat)
				local price = snap.bailPrice
				-- leave the Bank one dollar short
				local short = bank:balance() - (price - 1)
				t.assert(bank:debit(short, "TestRunner drain", nil), "could not drain the Bank")
				t.eq(bank:balance(), price - 1, "Bank one dollar short")
				local ok, why = heat:bail(payerName(t), "Ghost")
				t.eq(ok, false, "bail with the Bank short")
				t.log("refusal: " .. tostring(why))
				t.eq(bank:balance(), price - 1, "a refused bail touched the Bank")
				t.eq(heat:isJailed("Ghost"), true, "Ghost left the cell without bail")
			end,
		},
		{
			-- L1a (B18): the desk shop's POST BAIL row exists because the cell
			-- outlives the bell. This pins the server half it relies on.
			name = "the cell outlives the bell, and bail posts during SHOP",
			run = function(t)
				local heat = t.needService("heat")
				local bank = t.svc.bank
				t.startRun()
				drainArrest(t, heat)
				arrestGhost(t, heat)
				t.bell()
				t.eq(t.svc.round.phase, t.Config.PHASE.SHOP, "phase after the bell")
				local snap = heat:snapshot()
				t.eq(#snap.custody, 1, "custody in SHOP (what the shop row draws)")
				t.assert((tonumber(snap.bailPrice) or 0) > 0, "a bail price in SHOP")
				local b0 = bank:balance()
				local ok, msg = heat:bail(payerName(t), "Ghost")
				t.assert(ok, "bail refused in SHOP: " .. t.fmt(msg))
				t.eq(bank:balance(), b0 - snap.bailPrice, "Bank after bail in SHOP")
				t.eq(#heat:snapshot().custody, 0, "custody after bail in SHOP")
			end,
		},
		{
			name = "the cell empties when the run ends",
			run = function(t)
				local heat = t.needService("heat")
				t.startRun()
				drainArrest(t, heat)
				arrestGhost(t, heat)
				t.svc.round:stopRun()
				t.eq(#heat:snapshot().custody, 0, "custody after the run stopped")
			end,
		},
	},
}
