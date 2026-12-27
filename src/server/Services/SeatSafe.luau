--!strict
--[[
	SeatSafe — the ONE way the server stands a player up out of a seat
	(2026-10-05, the final verify pass).

	Measured in Play on Broke Street (client-owned player Humanoid, the
	trader VehicleSeats):
	  * `hum.Sit = false` on its own clears Occupant, SeatPart and the
	    SeatWeld in ONE frame (0.018 s) once the client has finished sitting,
	    and the client does not re-sit a body left standing on the cushion
	    (3 s watched).
	  * Destroying the SeatWeld from the server right after `Seat:Sit` leaves
	    `hum.SeatPart` pointing at the seat with no Occupant and no weld — for
	    good (1 trial in 2). `Seat:Sit(hum)` on that seat then "succeeds"
	    without seating anyone, and every check of `hum.SeatPart` lies.
	  * `hum.Sit = false` the same frame as `Seat:Sit` is overridden: the
	    client finishes sitting and the body is seated again (2 of 3).
	  * A stale SeatPart is cleared by `hum.Sit = true` then `false`.
	So: never destroy the weld and never Disable an occupied seat; say
	`Sit = false` (again, until the client agrees), and only once the seat is
	empty Disable it if the beat needs it to take nobody.

	    SeatSafe.standUp(hum, opts?) -> rec?   yields until the seat is empty
	        (normally one frame, at most opts.timeout, default 1 s).
	        opts.disable = true: the seat is Disabled AFTER it is empty;
	        rec = { seat, seatWas } for SeatSafe.restore(rec).
	        Last resort, only after the timeout: the weld is destroyed and
	        the stale SeatPart cleared.
	    SeatSafe.restore(rec)     the seat's Disabled back as it was
	    SeatSafe.clearStale(hum)  -> boolean  SeatPart with no matching
	        Occupant: cleared (Sit true, then false)
	    SeatSafe.isSeated(hum, seat?) -> boolean  REALLY seated: SeatPart,
	        Occupant and the weld all agree
	    SeatSafe.describe(hum, seat?) -> string   for test failures
]]

local RunService = game:GetService("RunService")

local SeatSafe = {}

local function isSeat(p: any): boolean
	return typeof(p) == "Instance" and (p:IsA("Seat") or p:IsA("VehicleSeat"))
end

function SeatSafe.isSeated(hum: Humanoid, seat: Instance?): boolean
	local sp: any = hum.SeatPart
	if not sp then return false end
	if seat and sp ~= seat then return false end
	return isSeat(sp) and sp.Occupant == hum and sp:FindFirstChild("SeatWeld") ~= nil
end

function SeatSafe.clearStale(hum: Humanoid): boolean
	local sp: any = hum.SeatPart
	if not sp then return false end
	if isSeat(sp) and sp.Occupant == hum then return false end
	hum.Sit = true
	task.wait(0.1)
	hum.Sit = false
	local t0 = os.clock()
	while hum.SeatPart ~= nil and os.clock() - t0 < 0.6 do RunService.Heartbeat:Wait() end
	return true
end

function SeatSafe.standUp(hum: Humanoid, opts: { disable: boolean?, timeout: number? }?): any?
	local o = opts or {}
	local seat: any = hum.SeatPart
	if not seat then
		if hum.Sit then hum.Sit = false end
		return nil
	end
	local timeout = o.timeout or 1
	local t0 = os.clock()
	local lastSay = -1
	local function empty(): boolean
		return seat.Occupant ~= hum and hum.SeatPart ~= seat
	end
	-- a SeatPart with no matching Occupant is the stale state: Sit = false
	-- does not clear it, Sit true-then-false does (measured)
	local function stale(): boolean
		return hum.SeatPart == seat and seat.Occupant ~= hum
	end
	while not empty() and os.clock() - t0 < timeout do
		if stale() then
			SeatSafe.clearStale(hum)
		elseif os.clock() - lastSay >= 0.15 then
			-- again every 0.15 s: a Sit = false said while the client is
			-- still sitting down is overridden by it
			lastSay = os.clock()
			hum.Sit = false
		end
		RunService.Heartbeat:Wait()
	end
	-- 2026-10-05 (the final full run): the client can re-report the seat a
	-- beat AFTER the server sees it empty (it was still finishing the sit),
	-- which left hum.SeatPart stale with no Occupant. Watch a short settle
	-- window and put it right if it comes back.
	local settle = os.clock()
	while os.clock() - settle < 0.35 do
		if hum.SeatPart == seat then
			if seat.Occupant == hum then hum.Sit = false else SeatSafe.clearStale(hum) end
		end
		RunService.Heartbeat:Wait()
	end
	if not empty() then
		local w = isSeat(seat) and seat:FindFirstChild("SeatWeld")
		if w then w:Destroy() end
		hum.Sit = false
		RunService.Heartbeat:Wait()
		if hum.SeatPart == seat and seat.Occupant ~= hum then SeatSafe.clearStale(hum) end
	end
	local rec = { seat = seat, seatWas = if isSeat(seat) then seat.Disabled else nil }
	if o.disable and isSeat(seat) then seat.Disabled = true end
	-- 2026-10-05 (the final runs, twice): the caller usually anchors and
	-- moves the body right after this returns, and a client that had not
	-- yet processed the stand-up then re-reports the old seat — a STALE
	-- SeatPart with no Occupant. Watch for it a little longer, in the
	-- background. Never touches a deliberate re-sit: it only acts on a stale
	-- SeatPart, or on THIS seat while it is still Disabled for the beat.
	local watch = o.watch or 1.5
	if watch > 0 then
		task.spawn(function()
			local w0 = os.clock()
			while os.clock() - w0 < watch and hum.Parent do
				local sp: any = hum.SeatPart
				if sp == seat then
					if seat.Occupant ~= hum then
						SeatSafe.clearStale(hum)
					elseif o.disable and isSeat(seat) and seat.Disabled then
						hum.Sit = false
					end
				elseif sp ~= nil and isSeat(sp) and sp.Occupant ~= hum then
					SeatSafe.clearStale(hum)
				end
				RunService.Heartbeat:Wait()
			end
		end)
	end
	return rec
end

function SeatSafe.restore(rec: any?)
	if not rec or not rec.seat or rec.seatWas == nil then return end
	pcall(function() rec.seat.Disabled = rec.seatWas == true end)
end

function SeatSafe.describe(hum: Humanoid?, seat: Instance?): string
	if not hum then return "no humanoid" end
	local sp: any = hum.SeatPart
	local char = hum.Parent
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local s: any = seat
	return ("SeatPart=%s (occupant %s) seat=%s disabled=%s occupant=%s weld=%s | Sit=%s state=%s seatedEnabled=%s platformStand=%s anchored=%s ws=%s ragdoll=%s carried=%s hp=%.0f"):format(
		sp and sp:GetFullName() or "nil",
		tostring(sp and isSeat(sp) and sp.Occupant and sp.Occupant.Parent and sp.Occupant.Parent.Name),
		s and s:GetFullName() or "-",
		tostring(s and isSeat(s) and s.Disabled),
		tostring(s and isSeat(s) and s.Occupant and s.Occupant.Parent and s.Occupant.Parent.Name),
		tostring(s and s:FindFirstChild("SeatWeld") ~= nil),
		tostring(hum.Sit), tostring(hum:GetState()),
		tostring(hum:GetStateEnabled(Enum.HumanoidStateType.Seated)),
		tostring(hum.PlatformStand), tostring(root and root.Anchored), tostring(hum.WalkSpeed),
		tostring(char and char:GetAttribute("BSRagdoll")), tostring(char and char:GetAttribute("BSCarried")),
		hum.Health)
end

return SeatSafe
