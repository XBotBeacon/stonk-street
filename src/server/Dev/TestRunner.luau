--!strict
--[[
	TestRunner — the probes the lead used to take by hand, as tests that run
	themselves and MEASURE.

	Every number in ISSUES.md's "eight scenes have run" entry was taken by a
	person typing into the MCP: sample the chimp's pivot, box-cast the pool
	props, read the goldfish bowl's bottom against DSK_Top. Each of those is
	a regression test that already had its expected value written down. This
	turns them into things that run again on the next change, and says which
	number moved.

	── THE CONTRACT (the dev panel is written against it) ────────────────

	    local runner = TestRunner.new(svc)
	    runner:list()   -> { { id = "Suite/name", suite, name, slow = bool? } }
	    runner:run(filter?, onProgress?) -> {
	        passed, failed, skipped, ms,
	        results = { { id, suite, name, ok, skipped?, ms, detail?, log? } },
	    }
	        filter nil = everything, "Suite" = one suite, "Suite/name" = one
	        test (both case-insensitive). Yields. onProgress(result) after
	        every test.
	    runner:isRunning() -> boolean

	  Additions, for callers that cannot sit on a yielding call (the MCP
	  executor times out long before a full run finishes):
	    runner:start(filter?) -> string        run in the background
	    runner:report()       -> table?        the last (or in-progress) report
	    runner:summary()      -> string        the same, as one printable string

	  From the MCP, go through the live hook, because `require` in the MCP VM
	  returns a FRESH module that has never seen Main's services:
	    local hook = game:GetService("ServerStorage").BS_Debug
	    hook:Invoke("tests", "run", "Config")            -- yields, returns the report
	    hook:Invoke("tests", "start", nil)               -- whole suite, background
	    hook:Invoke("tests", "summary")                  -- poll this

	── SUITES ────────────────────────────────────────────────────────────

	Every ModuleScript under script.Parent.Tests (src/server/Dev/Tests) is a
	suite, discovered on every list() and run(), and required from a CLONE
	so an edited suite is picked up without restarting the server (require
	caches by ModuleScript identity; see HANDOFF §2). A module whose name
	starts with "_" is skipped. Each returns

	    { suite = "Scenes", order = 30?, tests = {
	        { name = "...", slow = true?, timeout = 45?, run = function(t) ... end },
	    } }

	── THE `t` EACH TEST GETS ────────────────────────────────────────────

	  t.svc / t.Config / t.studio / t.id
	  t.assert(cond, msg) · t.fail(msg) · t.eq(actual, expected, msg)
	  t.near(actual, expected, tol, msg)
	  t.wait(s) · t.waitFor(fn, timeout, msg) -> value · t.log(...)
	  t.skip(reason)            ends the test, counted as skipped
	  t.player() / t.players() / t.character(plr?) -> (char, root, hum)?
	  t.needPlayer() / t.needCharacter() / t.needStudio(what)   skip if absent
	  t.startRun(difficulty?)   a run with the real players' names (or
	                            {"Tester"}), trading, the day clock FROZEN at
	                            36000s, the random rolls quietened, and the run
	                            DEV-TAINTED
	  t.taint(why?) · t.quiet()
	  t.bell()                  round:_enter(SHOP) — the real phase path, so
	                            every listener tears down exactly as at a bell
	  t.nextDay()               SHOP -> PREP -> TRADING the real way, frozen,
	                            tainted and quiet again
	  t.fortuneLand(id)         fortune:trigger(id), then wait for its land beat
	  t.events(prefix?) / t.waitEvent(id, phase, timeout)  Fortune's announcements
	  t.cleanup(fn) · t.connect(signal, fn)   torn down after the test, LIFO
	  t.geo                     measuring helpers (bounding boxes, overlap)

	── WHY EACH SAFETY RULE IS HERE ──────────────────────────────────────

	  * A STUDIO PLAYTEST WRITES TO THE REAL DATASTORE. Three probe runs
	    reached Andrew's profile on 2026-09-29 alone. So every run a test
	    touches is DEV-TAINTED (Round:markDevTainted), and not only by
	    t.startRun: this module registers a Round phase listener that re-marks
	    the run on EVERY phase while a test is running. It is registered in
	    Main BEFORE the award listener, so even a test that calls
	    round:startRun directly and then collapses the run cannot reach
	    save:awardRunToAll — the taint lands first on the same _notify.
	  * No test calls a Save method that writes. Endings go through
	    _collapse/_cashOut only after asserting devTainted == true.
	  * The runner refuses to start while a real, untainted run with players
	    is in progress in a live server — it would wreck their game. Studio is
	    exempt: it is your own machine and the run is yours to throw away.
	  * The day clock is frozen and the random rolls are held (Fortune's
	    elapsed pushed into its quiet window, the day's market events cleared,
	    the desk phone silenced), so a random SEC visit cannot walk through a
	    measurement and fail it for a reason that has nothing to do with the
	    code under test. News still posts; it only moves prices.

	── AFTER EVERY TEST ──────────────────────────────────────────────────

	  connections disconnected -> cleanups, LIFO, each guarded and timed ->
	  round:stopRun() if the test touched the round (never awards) ->
	  SetPieces' stage cleared -> the stunt folder cleared -> coffee lockouts
	  lifted. A teardown that throws fails the test that left the mess.

	Everything here is guarded: Main requires this inside a pcall, and a
	broken suite shows up as one failed "(load)" result, never as a server
	that does not boot.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any

local TestRunner = {}
TestRunner.__index = TestRunner

local DEFAULT_TIMEOUT = 30
local SLOW_TIMEOUT = 90
local CLEANUP_TIMEOUT = 12
local FROZEN_DAY = 36000      -- ten hours: nothing a test does outlasts it
local QUIET_ELAPSED = -1e9    -- Fortune's `elapsed`, deep inside QUIET_START

-- ─────────────────────────────────────────────────────────────────────
-- formatting: every failure message carries the measured values
-- ─────────────────────────────────────────────────────────────────────
local function fmt(v: any, depth: number?): string
	local d = depth or 0
	local ty = typeof(v)
	if ty == "number" then
		if v ~= v then return "NaN" end
		if v == math.huge then return "inf" end
		if v == -math.huge then return "-inf" end
		if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
		return string.format("%.4f", v)
	elseif ty == "string" then
		return string.format("%q", v)
	elseif ty == "Vector3" then
		return string.format("(%.3f, %.3f, %.3f)", v.X, v.Y, v.Z)
	elseif ty == "CFrame" then
		local p = v.Position
		return string.format("CFrame(%.3f, %.3f, %.3f)", p.X, p.Y, p.Z)
	elseif ty == "Instance" then
		local ok, full = pcall(function() return v:GetFullName() end)
		return ok and full or tostring(v)
	elseif ty == "table" then
		if d >= 1 then return "{…}" end
		local parts = {}
		local n = 0
		for k, val in pairs(v) do
			n += 1
			if n > 8 then
				table.insert(parts, "…")
				break
			end
			local key = if typeof(k) == "string" then k else "[" .. fmt(k, 1) .. "]"
			table.insert(parts, key .. "=" .. fmt(val, d + 1))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(v)
end
TestRunner.fmt = fmt

-- An assertion failure and a skip are both thrown as tables, so the pcall on
-- the far side can tell them from a runtime error (which gets a traceback).
local function throwFail(msg: string)
	error({ __bsTestFail = msg }, 0)
end
local function throwSkip(reason: string)
	error({ __bsTestSkip = reason }, 0)
end

local function errorHandler(err: any): any
	if typeof(err) == "table" and (err.__bsTestFail ~= nil or err.__bsTestSkip ~= nil) then
		return err
	end
	local tb = debug.traceback(tostring(err), 2)
	-- the first few frames are the ones that say where; the rest is the runner
	local lines = string.split(tb, "\n")
	local keep = {}
	for i = 1, math.min(#lines, 6) do table.insert(keep, lines[i]) end
	return { __bsTestError = table.concat(keep, "\n") }
end

-- ─────────────────────────────────────────────────────────────────────
-- filter matching (pure; unit-tested in lune)
-- ─────────────────────────────────────────────────────────────────────
function TestRunner._matches(filter: string?, suite: string, name: string): boolean
	if filter == nil then return true end
	-- "A | B/name | C" matches any of its parts (test names contain commas)
	if string.find(filter, "|", 1, true) then
		for _, one in ipairs(string.split(filter, "|")) do
			if TestRunner._matches(one, suite, name) then return true end
		end
		return false
	end
	local f = string.lower((string.gsub(filter, "^%s*(.-)%s*$", "%1")))
	if f == "" or f == "*" then return true end
	local s = string.lower(suite)
	if f == s then return true end
	return f == s .. "/" .. string.lower(name)
end

-- ─────────────────────────────────────────────────────────────────────
-- measuring helpers, handed to every test as t.geo
-- ─────────────────────────────────────────────────────────────────────
local geo = {}

function geo.corners(cf: CFrame, size: Vector3): { Vector3 }
	local h = size / 2
	local out = {}
	for _, sx in ipairs({ -1, 1 }) do
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				table.insert(out, (cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)))
			end
		end
	end
	return out
end

-- The box of a Model or a BasePart: (cframe, size).
function geo.box(inst: Instance): (CFrame, Vector3)
	if inst:IsA("BasePart") then
		return inst.CFrame, inst.Size
	end
	return (inst :: Model):GetBoundingBox()
end

-- World min / max Y over the oriented box. For a model that is only yawed,
-- this is exactly the lowest / highest point of its bounding box.
function geo.minY(inst: Instance): number
	local cf, size = geo.box(inst)
	local m = math.huge
	for _, c in ipairs(geo.corners(cf, size)) do m = math.min(m, c.Y) end
	return m
end

function geo.maxY(inst: Instance): number
	local cf, size = geo.box(inst)
	local m = -math.huge
	for _, c in ipairs(geo.corners(cf, size)) do m = math.max(m, c.Y) end
	return m
end

-- Horizontal distance: the one every "got within N studs" claim means.
function geo.flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function geo.parts(inst: Instance): { BasePart }
	local out = {}
	if inst:IsA("BasePart") then table.insert(out, inst) end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(out, d) end
	end
	return out
end

-- The usual set of things a scene measurement must not count as furniture:
-- every character, and every folder the dev-facing services litter into.
function geo.defaultExclude(extra: { Instance }?): { Instance }
	local list: { Instance } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(list, p.Character) end
	end
	for _, name in ipairs({ "BrokeStreet_Stage", "BrokeStreet_Stunts", "BrokeStreet_Interact", "BrokeStreet_Pranks" }) do
		local f = workspace:FindFirstChild(name)
		if f then table.insert(list, f) end
	end
	-- loose rigs SetPieces parents straight into workspace
	for _, c in ipairs(workspace:GetChildren()) do
		if c:IsA("Model") and (c.Name == "INT_Intern" or c.Name == "SEC_Agent" or c.Name == "SET_Officer"
			or c.Name:sub(1, 4) == "NPC_") then   -- the plumber, the courier, the sunbathers
			table.insert(list, c)
		end
	end
	for _, e in ipairs(extra or {}) do table.insert(list, e) end
	return list
end

--[[
	What does `inst` overlap? One oriented box per BasePart, shrunk by `inset`
	on every face (so a prop RESTING on the floor or a desk does not count as
	intersecting it), queried against the world minus `exclude`.

	An invisible volume that nothing collides with (a prompt anchor, a
	trigger zone) is not furniture and is not reported. Returns a list of
	"part (of model)" strings, deduplicated, and empty when clear.
]]
-- (2026-10-17) `skipMesh`: leave out the inert Blender skins (parts under a BSMesh model);
-- their oriented boxes overstate a tilted mesh (GERALD's plate wedge), so a caller that
-- measures the skin some other way can check only the Parts here.
function geo.overlaps(inst: Instance, exclude: { Instance }?, inset: number?, skipMesh: boolean?): { string }
	local pad = inset or 0.06
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = geo.defaultExclude(exclude)
	table.insert(skip, inst)
	params.FilterDescendantsInstances = skip
	local seen: { [string]: boolean } = {}
	local out = {}
	for _, p in ipairs(geo.parts(inst)) do
		local owner = p:FindFirstAncestorWhichIsA("Model")
		local skin = skipMesh and owner ~= nil and owner ~= inst and owner:GetAttribute("BSMesh") ~= nil
		if skin then continue end
		local size = Vector3.new(
			math.max(p.Size.X - 2 * pad, 0.02),
			math.max(p.Size.Y - 2 * pad, 0.02),
			math.max(p.Size.Z - 2 * pad, 0.02))
		for _, hit in ipairs(workspace:GetPartBoundsInBox(p.CFrame, size, params)) do
			if not hit:IsA("Terrain") and not (hit.Transparency >= 1 and not hit.CanCollide) then
				local owner = hit:FindFirstAncestorOfClass("Model")
				local label = hit.Name .. (if owner then " (" .. owner.Name .. ")" else "")
				if not seen[label] then
					seen[label] = true
					table.insert(out, label)
				end
			end
		end
	end
	return out
end

-- The floor under a point, by raycast from `from` studs up, ignoring the
-- usual litter. nil if nothing is under it.
function geo.floorAt(pos: Vector3, exclude: { Instance }?, from: number?): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = geo.defaultExclude(exclude)
	local up = from or 3
	local hit = workspace:Raycast(Vector3.new(pos.X, pos.Y + up, pos.Z), Vector3.new(0, -(up + 20), 0), params)
	return hit and hit.Position.Y or nil
end

function geo.stage(): { Instance }
	local f = workspace:FindFirstChild("BrokeStreet_Stage")
	return f and f:GetChildren() or {}
end

function geo.stageNamed(name: string): { Instance }
	local out = {}
	for _, c in ipairs(geo.stage()) do
		if c.Name == name then table.insert(out, c) end
	end
	return out
end

TestRunner.geo = geo

-- ─────────────────────────────────────────────────────────────────────
-- construction
-- ─────────────────────────────────────────────────────────────────────
--[[
	`opts` exists for the offline harness only (tools-side lune tests mock
	the folder, the require and the clock). Main passes nothing.
]]
function TestRunner.new(svc: { [string]: any }, opts: { [string]: any }?)
	local self = setmetatable({}, TestRunner)
	local o = opts or {}
	self.svc = svc
	self._folder = o.folder
	self._require = o.require
	self._isStudio = o.isStudio
	self._running = false
	self._current = nil :: string?
	self._last = nil :: any
	self._tap = nil :: { any }?

	-- One Fortune listener for the life of the server. It records only while
	-- a test is running (t.events / t.waitEvent / t.fortuneLand).
	local fortune = svc.fortune
	if fortune and fortune.onEvent then
		fortune:onEvent(function(payload)
			local tap = self._tap
			if tap then
				table.insert(tap, { at = os.clock(), payload = payload })
			end
		end)
	end

	-- The taint backstop. See the header: registered before Main's award
	-- listener, so it runs first on every _notify.
	local round = svc.round
	if round and round.addPhaseListener then
		round:addPhaseListener(function(phase: string)
			if self._running and round.markDevTainted then
				round:markDevTainted("TestRunner " .. tostring(self._current or "") .. " @" .. tostring(phase))
			end
		end)
	end
	return self
end

function TestRunner:isRunning(): boolean
	return self._running
end

function TestRunner:_studio(): boolean
	if self._isStudio ~= nil then return self._isStudio == true end
	return RunService:IsStudio()
end

function TestRunner:_testsFolder(): Instance?
	if self._folder then return self._folder end
	local here = script.Parent
	return here and here:FindFirstChild("Tests") or nil
end

-- Require a suite from a clone, so the edited copy on disk is what runs.
-- Parented beside the Tests folder while it loads (as MarketSweep does with
-- Config) and destroyed after; the module table survives the Destroy.
function TestRunner:_requireFresh(module: Instance): (boolean, any)
	if self._require then
		return pcall(self._require, module)
	end
	local clone = module:Clone()
	clone.Name = "_loading_" .. module.Name
	clone.Parent = module.Parent and module.Parent.Parent or nil
	local ok, res = pcall(require, clone :: any)
	clone:Destroy()
	return ok, res
end

--[[
	Discover and load every suite. Returns (suites, loadErrors), suites
	sorted by `order` then name, each { suite, order, tests = {...} }.
]]
function TestRunner:_load(): ({ any }, { any })
	local suites, errors = {}, {}
	local folder = self:_testsFolder()
	if not folder then
		table.insert(errors, { suite = "Runner", detail = "no Tests folder beside TestRunner" })
		return suites, errors
	end
	local modules = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("ModuleScript") and string.sub(child.Name, 1, 1) ~= "_" then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a, b) return a.Name < b.Name end)

	for _, m in ipairs(modules) do
		local ok, res = self:_requireFresh(m)
		if not ok then
			table.insert(errors, { suite = m.Name, detail = "failed to load: " .. tostring(res) })
		elseif typeof(res) ~= "table" or typeof(res.tests) ~= "table" then
			table.insert(errors, { suite = m.Name, detail = "module does not return { suite, tests = {...} }" })
		else
			local name = typeof(res.suite) == "string" and res.suite or m.Name
			local seen: { [string]: boolean } = {}
			local tests = {}
			local bad = nil
			for i, test in ipairs(res.tests) do
				if typeof(test) ~= "table" or typeof(test.name) ~= "string" or typeof(test.run) ~= "function" then
					bad = ("test #%d has no name or no run function"):format(i)
					break
				end
				local key = string.lower(test.name)
				if seen[key] then
					bad = ("two tests are called %q"):format(test.name)
					break
				end
				seen[key] = true
				table.insert(tests, test)
			end
			if bad then
				table.insert(errors, { suite = name, detail = bad })
			else
				table.insert(suites, { suite = name, order = tonumber(res.order) or 100, tests = tests })
			end
		end
	end
	table.sort(suites, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.suite < b.suite
	end)
	return suites, errors
end

function TestRunner:list(): { any }
	local suites, errors = self:_load()
	local out = {}
	for _, s in ipairs(suites) do
		for _, test in ipairs(s.tests) do
			table.insert(out, {
				id = s.suite .. "/" .. test.name,
				suite = s.suite,
				name = test.name,
				slow = test.slow == true or nil,
			})
		end
	end
	for _, e in ipairs(errors) do
		table.insert(out, { id = e.suite .. "/(load)", suite = e.suite, name = "(load)" })
	end
	return out
end

-- ─────────────────────────────────────────────────────────────────────
-- the guard
-- ─────────────────────────────────────────────────────────────────────
function TestRunner:_refusal(): string?
	if self._running then
		return "The tests are already running (" .. tostring(self._current) .. ")."
	end
	-- S1 (2026-10-05): outside Studio, only in a private server with nobody
	-- but developers in it (Services/DevGate). Tests move bodies, money and
	-- the run; strangers in a public server must never be in the blast.
	if not self:_studio() then
		local okG, DevGate = pcall(function()
			return require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DevGate", 5) :: ModuleScript) :: any
		end)
		if not okG or not DevGate then
			return "DevGate is missing, so a live server cannot prove it is private. Refused."
		end
		local allowed, why = DevGate.mutationsAllowed()
		if not allowed then
			return DevGate.REFUSAL:format(why)
		end
	end
	local round = self.svc.round
	if round and round.running and not round.devTainted and #Players:GetPlayers() > 0 and not self:_studio() then
		return ("A real run is in progress (day %s, %d player(s), not dev-tainted). The tests would wreck it; run them from the lobby.")
			:format(tostring(round.day), #Players:GetPlayers())
	end
	return nil
end

-- ─────────────────────────────────────────────────────────────────────
-- the per-test context
-- ─────────────────────────────────────────────────────────────────────
function TestRunner:_context(id: string, state: any): any
	local svc = self.svc
	local runner = self
	local t: any = {}
	t.svc = svc
	t.Config = Config
	t.studio = self:_studio()
	t.id = id
	t.geo = geo
	t.fmt = fmt

	function t.log(...)
		local parts = {}
		for i = 1, select("#", ...) do
			local v = select(i, ...)
			parts[i] = if typeof(v) == "string" then v else fmt(v)
		end
		table.insert(state.log, table.concat(parts, " "))
	end

	function t.fail(msg: string?)
		throwFail(tostring(msg or "failed"))
	end

	function t.assert(cond: any, msg: string?)
		if not cond then throwFail(tostring(msg or "assertion failed")) end
		return cond
	end

	function t.eq(actual: any, expected: any, msg: string?)
		if actual ~= expected then
			throwFail(("%s: expected %s, got %s"):format(tostring(msg or "not equal"), fmt(expected), fmt(actual)))
		end
		return actual
	end

	function t.near(actual: any, expected: any, tol: number, msg: string?)
		local a, e = tonumber(actual), tonumber(expected)
		if a == nil or e == nil or math.abs(a - e) > tol then
			throwFail(("%s: expected %s ±%s, got %s (off by %s)"):format(
				tostring(msg or "not near"), fmt(expected), fmt(tol), fmt(actual),
				(a and e) and fmt(math.abs(a - e)) or "?"))
		end
		return a
	end

	function t.skip(reason: string?)
		throwSkip(tostring(reason or "skipped"))
	end

	function t.wait(s: number?)
		return task.wait(s)
	end

	function t.waitFor(fn: () -> any, timeout: number?, msg: string?): any
		local deadline = os.clock() + (timeout or 5)
		while true do
			local v = fn()
			if v then return v end
			if os.clock() >= deadline then
				throwFail(("%s (waited %ss)"):format(tostring(msg or "condition never became true"), fmt(timeout or 5)))
			end
			task.wait()
		end
	end

	function t.cleanup(fn: () -> ())
		table.insert(state.cleanups, fn)
	end

	function t.connect(signal: any, fn: (...any) -> ())
		local c = signal:Connect(fn)
		table.insert(state.connections, c)
		return c
	end

	-- players
	function t.players(): { Player }
		return Players:GetPlayers()
	end
	function t.player(): Player?
		return Players:GetPlayers()[1]
	end
	function t.character(plr: Player?): (Model?, BasePart?, Humanoid?)
		local p = plr or Players:GetPlayers()[1]
		local char = p and p.Character
		if not char then return nil, nil, nil end
		local root = char:FindFirstChild("HumanoidRootPart")
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then return nil, nil, nil end
		return char, root, hum
	end
	function t.needStudio(what: string?)
		if not t.studio then throwSkip((what or "this test") .. " is Studio-only") end
	end
	function t.needPlayer(): Player
		local p = Players:GetPlayers()[1]
		if not p then throwSkip("no player in the server (start Play, not Run)") end
		return p :: Player
	end
	function t.needCharacter(): (Player, Model, BasePart, Humanoid)
		local p = t.needPlayer()
		local char, root, hum = t.character(p)
		if not char then throwSkip("the player has no live character") end
		return p, char :: Model, root :: BasePart, hum :: Humanoid
	end
	--[[
		2026-10-05: sit the player in `seat` and wait until they are REALLY in
		it (SeatSafe.isSeated: SeatPart, Occupant and the weld agree — a stale
		SeatPart alone used to pass "hum.SeatPart == seat"). A stale SeatPart
		left by an earlier beat is cleared first. On a miss the message says
		why (SeatSafe.describe).
	]]
	function t.sitIn(seat: any, hum: Humanoid, root: BasePart, timeout: number?, msg: string?)
		local SeatSafe = require(game:GetService("ServerScriptService").Server.Services.SeatSafe) :: any
		SeatSafe.clearStale(hum)
		if hum.SeatPart and hum.SeatPart ~= seat then SeatSafe.standUp(hum) end
		root.CFrame = seat.CFrame + Vector3.new(0, 3, 0)
		seat:Sit(hum)
		local deadline = os.clock() + (timeout or 3)
		while not SeatSafe.isSeated(hum, seat) do
			if os.clock() >= deadline then
				throwFail(("%s (waited %ss): %s"):format(tostring(msg or "could not sit in the chair"),
					fmt(timeout or 3), SeatSafe.describe(hum, seat)))
			end
			task.wait()
		end
	end

	function t.needService(name: string): any
		local s = svc[name]
		if s == nil then throwSkip("svc." .. name .. " is not wired (failed to load?)") end
		return s
	end

	-- the run
	function t.taint(why: string?)
		local round = svc.round
		if round and round.markDevTainted then
			round:markDevTainted("TestRunner " .. id .. (if why then " " .. why else ""))
		end
	end

	--[[
		Hold every random roll for the rest of the day. Fortune's `elapsed`
		deep in its QUIET_START window stops both its own budget and the
		colour budget from rolling, while anything already pending (a test's
		own fortune:trigger) still lands; the market's scheduled events are
		cleared; the desk phone is pushed to never. All in-run fields.
	]]
	function t.quiet()
		local fortune, events, calls = svc.fortune, svc.events, svc.calls
		if fortune then fortune.elapsed = QUIET_ELAPSED end
		if events and typeof(events._scheduled) == "table" then table.clear(events._scheduled) end
		if calls then calls.nextRing = math.huge end
	end

	function t.startRun(difficulty: string?): { string }
		local round = svc.round
		if not round then throwFail("svc.round is missing") end
		state.touched = true
		local names = {}
		for _, p in ipairs(Players:GetPlayers()) do table.insert(names, p.Name) end
		if #names == 0 then names = { "Tester" } end
		round:startRun(names, difficulty or "Broker")
		t.taint("startRun")
		round:_beginTrading()
		round:_enter(Config.PHASE.TRADING, FROZEN_DAY)
		t.taint("startRun")
		t.quiet()
		if not round.running or round.phase ~= Config.PHASE.TRADING then
			throwFail(("startRun: expected a running TRADING day, got running=%s phase=%s")
				:format(tostring(round.running), tostring(round.phase)))
		end
		if round.devTainted ~= true then
			throwFail("startRun: the run is NOT dev-tainted — refusing to go on")
		end
		return names
	end

	-- The bell through the real phase path: every listener hears SHOP, the
	-- same as the end of a real day, and the clock stays frozen in it.
	function t.bell()
		local round = svc.round
		state.touched = true
		round:_enter(Config.PHASE.SHOP, FROZEN_DAY)
		t.taint("bell")
	end

	function t.nextDay()
		local round = svc.round
		state.touched = true
		local before = round.day
		round:_beginPrep()
		if round.day ~= before + 1 then
			throwFail(("nextDay: Round refused to start day %d (cap %s)"):format(before + 1, tostring(round:dayCap())))
		end
		round:_beginTrading()
		round:_enter(Config.PHASE.TRADING, FROZEN_DAY)
		t.taint("nextDay")
		t.quiet()
	end

	-- Fortune's announcements since this test began.
	function t.events(prefix: string?): { any }
		local out = {}
		for _, e in ipairs(runner._tap or {}) do
			local pid = e.payload and e.payload.id
			if prefix == nil or (typeof(pid) == "string" and string.sub(pid, 1, #prefix) == prefix) then
				table.insert(out, e.payload)
			end
		end
		return out
	end

	-- `after` is a t.tapMark() taken before the trigger, so an older beat
	-- with the same id cannot satisfy the wait.
	function t.findEvent(eventId: string, phase: string?, after: number?): any?
		local tap = runner._tap or {}
		for i = (after or 0) + 1, #tap do
			local p = tap[i].payload
			if p and p.id == eventId and (phase == nil or p.phase == phase) then return p end
		end
		return nil
	end

	function t.waitEvent(eventId: string, phase: string?, timeout: number?, after: number?): any
		return t.waitFor(function()
			return t.findEvent(eventId, phase, after)
		end, timeout or 8, ("no %s beat for %s"):format(tostring(phase or "any"), eventId))
	end

	function t.tapMark(): number
		return #(runner._tap or {})
	end

	--[[
		Trigger a Fortune or colour row by id and wait for it to LAND. Through
		fortune:trigger, so the telegraph, the land beat and every onEvent
		listener (SetPieces, Interactables) run exactly as for a rolled event.
	]]
	function t.fortuneLand(fid: string, timeout: number?): any
		local fortune = svc.fortune
		if not fortune then throwFail("svc.fortune is missing") end
		local mark = t.tapMark()
		fortune:trigger(fid)
		local pend = fortune.pending
		if not pend or not pend.def or pend.def.id ~= fid then
			throwFail("fortune:trigger(" .. fid .. ") did not telegraph it (unknown id?)")
		end
		local tel = tonumber((Config.FORTUNE or {}).TELEGRAPH) or 4
		return t.waitEvent("FORTUNE_" .. fid, "land", timeout or (tel + 4), mark)
	end

	return t
end

-- ─────────────────────────────────────────────────────────────────────
-- running one test
-- ─────────────────────────────────────────────────────────────────────
-- Run fn in its own thread; true if it finished inside `timeout`.
local function guarded(fn: () -> (), timeout: number): (boolean, string?)
	local done, err = false, nil
	local thread = task.spawn(function()
		local ok, e = xpcall(fn, errorHandler)
		if not ok then
			if typeof(e) == "table" then
				-- the first line carries file:line; the stack below is noise here
				err = string.split(tostring(e.__bsTestFail or e.__bsTestSkip or e.__bsTestError), "\n")[1]
			else
				err = tostring(e)
			end
		end
		done = true
	end)
	local deadline = os.clock() + timeout
	while not done and os.clock() < deadline do
		task.wait(0.05)
	end
	if not done then
		pcall(task.cancel, thread)
		return false, ("timed out after %.1fs"):format(timeout)
	end
	return err == nil, err
end

--[[
	2026-10-05 (final verify): the PLAYER, put back after every test. Three
	tests passed alone and failed only in a full run ("could not sit in the
	chair", the RUNNING camera tests, "long and narrow") because an earlier
	test left the character in a state no later test expected. Each beat is
	still expected to restore the body itself (the suites assert that); this
	only stops one test's leftovers from failing the next, and it SAYS what
	it had to fix ("teardown reset: …" in the test's log, and runner.resetLog)
	so a leak is never hidden.
	Baseline: StarterPlayer's walk/jump settings, and the character's body
	scales and every map seat's Disabled as first seen in this run.
]]
local StarterPlayer = game:GetService("StarterPlayer")
local SCALES = { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale", "BodyProportionScale", "BodyTypeScale" }

function TestRunner:_baseline()
	local b = { chars = {}, seats = {} }
	-- FLAKES (2026-10-22): every swivel chair's home, taken ONCE per server (the first
	-- run), so a second run in the same Play session measures against the desk, not
	-- against wherever the first run left the chair
	local first = self._chairHome == nil
	if first then self._chairHome = {} end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then b.seats[d] = d.Disabled end
		-- the SEAT's frame, not the model's pivot: with no PrimaryPart a Model's pivot is
		-- its WorldPivot, which does not follow physics (TraderStation_4's pivot stayed at
		-- its desk while its seat was 30 studs away, measured)
		if first and d:IsA("VehicleSeat") and d.Name == "CHR_VehicleSeat" and d.Parent and d.Parent.Name == "CHR_Chair" then
			self._chairHome[d] = d.CFrame
		end
	end
	self._base = b
end

--[[
	FLAKES (2026-10-22): the chairs. A CHR_Chair is a physics object while somebody is
	in it (ChairService), so a test that sits the player can leave it a little (or a
	lot) off its desk; the next test that sits in it then starts from a chair pressed
	into something. Every empty, settled chair that is off its home is put back, and
	it is SAID (the "teardown reset" log line names the test that left it).
]]
local CHAIR_MOVE_TOL = 0.05
local CHAIR_TURN_TOL = math.rad(1)
function TestRunner:_resetChairs(): { string }
	local fixed = {}
	for seat, home in pairs(self._chairHome or {}) do
		local chair = seat.Parent
		if chair and chair.Parent and chair:IsA("Model") then
			local now = seat.CFrame
			local d = (now.Position - home.Position).Magnitude
			local _, turn = home:ToObjectSpace(now):ToAxisAngle()
			if (d > CHAIR_MOVE_TOL or math.abs(turn) > CHAIR_TURN_TOL) and not seat.Occupant then
				local station = chair.Parent.Name
				-- just stood up out of it: ChairService anchors it SETTLE_DELAY (0.35 s) later
				local t0 = os.clock()
				while not seat.Anchored and not seat.Occupant and os.clock() - t0 < 1 do task.wait(0.05) end
				now = seat.CFrame
				if not seat.Anchored then
					table.insert(fixed, ("chair at %s %.2f studs / %.0f deg off its desk, still settling (left)"):format(station, d, math.deg(turn)))
				else
					-- the whole welded chair, moved by the seat's offset from home
					chair:PivotTo((home * now:Inverse()) * chair:GetPivot())
					table.insert(fixed, ("chair at %s %.2f studs / %.0f deg off its desk (put back)"):format(station, d, math.deg(turn)))
				end
			end
		end
	end
	return fixed
end

function TestRunner:_resetPlayers(): { string }
	local fixed = {}
	local b = self._base
	if not b then return fixed end
	local SeatSafe = require(game:GetService("ServerScriptService").Server.Services.SeatSafe) :: any
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if char and hum and root and hum.Health > 0 then
			local base = b.chars[char]
			if not base then
				base = { scales = {} }
				for _, n in ipairs(SCALES) do
					local v = hum:FindFirstChild(n)
					if v and v:IsA("NumberValue") then base.scales[n] = v.Value end
				end
				b.chars[char] = base
			end
			local function fix(what: string) table.insert(fixed, plr.Name .. ": " .. what) end
			if hum.SeatPart then
				local real = SeatSafe.isSeated(hum)
				if real then SeatSafe.standUp(hum) else SeatSafe.clearStale(hum) end
				fix(if real then "left seated" else "STALE SeatPart (no occupant) cleared")
			end
			if root.Anchored then root.Anchored = false fix("root anchored") end
			if hum.PlatformStand then hum.PlatformStand = false fix("PlatformStand") end
			if not hum.AutoRotate then hum.AutoRotate = true fix("AutoRotate off") end
			if not hum:GetStateEnabled(Enum.HumanoidStateType.Seated) then
				hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
				fix("Seated state disabled")
			end
			local ws = if StarterPlayer.CharacterWalkSpeed > 0 then StarterPlayer.CharacterWalkSpeed else 16
			if math.abs(hum.WalkSpeed - ws) > 0.01 then fix(("WalkSpeed %.1f"):format(hum.WalkSpeed)) hum.WalkSpeed = ws end
			if hum.UseJumpPower then
				if math.abs(hum.JumpPower - StarterPlayer.CharacterJumpPower) > 0.01 then
					fix(("JumpPower %.1f"):format(hum.JumpPower)) hum.JumpPower = StarterPlayer.CharacterJumpPower
				end
			elseif math.abs(hum.JumpHeight - StarterPlayer.CharacterJumpHeight) > 0.01 then
				fix(("JumpHeight %.1f"):format(hum.JumpHeight)) hum.JumpHeight = StarterPlayer.CharacterJumpHeight
			end
			for n, v0 in pairs(base.scales) do
				local v = hum:FindFirstChild(n)
				if v and v:IsA("NumberValue") and math.abs(v.Value - v0) > 1e-3 then
					fix(("%s %.3f (was %.3f)"):format(n, v.Value, v0))
					v.Value = v0
				end
			end
			for _, a in ipairs({ "BSRagdoll", "BSCarried" }) do
				if char:GetAttribute(a) == true then fix(a .. " still set (left alone)") end
			end
		end
	end
	for seat, was in pairs(b.seats) do
		if seat.Parent and seat.Disabled ~= was and not seat.Occupant then
			table.insert(fixed, ("seat %s left Disabled=%s"):format(seat:GetFullName(), tostring(seat.Disabled)))
			seat.Disabled = was
		end
	end
	-- FLAKES (2026-10-22): and the chairs back on their desks
	local okC, chairs = pcall(function() return self:_resetChairs() end)
	if okC then
		for _, f in ipairs(chairs) do table.insert(fixed, f) end
	else
		table.insert(fixed, "chair reset errored: " .. tostring(chairs))
	end
	return fixed
end

--[[
	FLAKES (2026-10-22): the fuller reset BETWEEN SUITES. A suite may rely on its own
	earlier tests (state carried test to test), so this runs only where one suite hands
	over to the next. What it puts right, it logs ("suite reset: …" in resetLog):
	  * a golf round still open (the dev rounds and the course ones);
	  * a TESTER loan (cosmetics or tools) still lent;
	  * the client's leftovers, through the camera probe (Studio): a beat still
	    holding the camera, BSNoBounds, snapped tweens, and a paycheck open or still
	    pending from the last suite's run end (it covers every gui, new ones too:
	    the UiCorners fixtures); a PromptGate key still held is reported;
	  * the body back on its feet on open floor at (4, 8): a 10x10 box is clear of
	    anything solid or any seat at every 4-stud point from (-8, 4) to (16, 12)
	    (measured; NOT (0, 20), which is TraderStation_4's chair), so no suite starts
	    against a wall, in a chair, or on the far side of the office.
]]
local NEUTRAL_XZ = Vector2.new(4, 8)
function TestRunner:_suiteReset(): { string }
	local svc = self.svc
	local fixed = {}
	local golf = svc.interact and svc.interact.golf
	if golf and typeof(golf.rounds) == "table" and golf._abandon then
		for name, rec in pairs(table.clone(golf.rounds)) do
			local ok = pcall(function() golf:_abandon(rec, "test reset") end)
			table.insert(fixed, ("golf round of %s still open (%s)"):format(tostring(name), if ok then "abandoned" else "abandon errored"))
		end
	end
	local tester = svc.tester
	-- the last test's run end may have just sent a paycheck: let it land on the
	-- client first, so the client's reset below drops it
	task.wait(0.5)
	for _, plr in ipairs(Players:GetPlayers()) do
		if tester and tester.unlend then
			local n = 0
			local w = svc.wardrobe
			if w and w.loansOf then
				for _ in pairs(w:loansOf(plr)) do n += 1 end
			end
			for _ in pairs((tester.toolLoans or {})[plr.UserId] or {}) do n += 1 end
			if n > 0 then
				pcall(function() tester:unlend(plr, nil) end)
				table.insert(fixed, ("%s: %d TESTER loan(s) still out (given back)"):format(plr.Name, n))
			end
		end
		if RunService:IsStudio() then
			local f = game:GetService("ReplicatedStorage"):FindFirstChild("BS_CameraProbe")
			if f and f:IsA("RemoteFunction") then
				local done, res = false, nil
				task.spawn(function()
					local ok, r = pcall(function() return f:InvokeClient(plr, "reset") end)
					res = if ok then r else nil
					done = true
				end)
				local t0 = os.clock()
				while not done and os.clock() - t0 < 4 do task.wait(0.05) end
				if typeof(res) == "table" then
					for _, line in ipairs(res) do table.insert(fixed, plr.Name .. " (client): " .. tostring(line)) end
				end
			end
		end
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if char and hum and root and hum.Health > 0 and not hum.SeatPart and not root.Anchored then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { char }
			local floor = workspace:Raycast(Vector3.new(NEUTRAL_XZ.X, 5, NEUTRAL_XZ.Y), Vector3.new(0, -20, 0), rp)
			if floor then
				root.AssemblyLinearVelocity = Vector3.zero
				char:PivotTo(CFrame.new(NEUTRAL_XZ.X, floor.Position.Y + hum.HipHeight + root.Size.Y / 2 + 0.3, NEUTRAL_XZ.Y))
			end
		end
	end
	return fixed
end

function TestRunner:_teardown(state: any, logLine: (string) -> ())
	local svc = self.svc
	local problems = {}
	local function step(label: string, fn: () -> ())
		local ok, err = guarded(fn, CLEANUP_TIMEOUT)
		if not ok then
			table.insert(problems, label .. ": " .. tostring(err))
		end
	end

	for _, c in ipairs(state.connections) do
		pcall(function() c:Disconnect() end)
	end
	for i = #state.cleanups, 1, -1 do
		step("cleanup #" .. i, state.cleanups[i])
	end

	local round = svc.round
	if round then
		local touched = state.touched
			or round.running ~= state.wasRunning
			or round.phase ~= state.phaseBefore
		if touched and (round.running or round.phase ~= Config.PHASE.LOBBY) then
			step("round:stopRun", function() round:stopRun() end)
		end
	end
	local sp = svc.setPieces
	if sp and sp._clearStage then
		step("setPieces:_clearStage", function() sp:_clearStage() end)
	end
	local st = svc.stunts
	if st and st.stageCount and st:stageCount() > 0 and st._clearAll then
		step("stunts:_clearAll", function() st:_clearAll() end)
	end
	local pranks = svc.pranks
	if pranks and pranks.clearAll then
		step("pranks:clearAll", function() pranks:clearAll() end)
	end
	local trade = svc.trade
	if trade and trade.clearAway then
		step("trade:clearAway", function() trade:clearAway() end)
	end
	task.wait()
	-- 2026-10-05: the player and the seats back to the run's baseline (logged)
	do
		local ok, fixedOrErr = pcall(function() return self:_resetPlayers() end)
		if ok then
			for _, f in ipairs(fixedOrErr :: any) do
				logLine("teardown reset: " .. f)
				if self.resetLog then table.insert(self.resetLog, (self._current or "?") .. " — " .. f) end
			end
		else
			logLine("teardown reset errored: " .. tostring(fixedOrErr))
		end
	end
	for _, p in ipairs(problems) do logLine("teardown " .. p) end
	return problems
end

function TestRunner:_runOne(suiteName: string, test: any): any
	local id = suiteName .. "/" .. test.name
	local round = self.svc.round
	local state = {
		log = {} :: { string },
		cleanups = {} :: { () -> () },
		connections = {} :: { any },
		touched = false,
		wasRunning = round and round.running or false,
		phaseBefore = round and round.phase or nil,
	}
	self._current = id
	self._tap = {}
	local t = self:_context(id, state)
	local timeout = tonumber(test.timeout) or (if test.slow then SLOW_TIMEOUT else DEFAULT_TIMEOUT)

	local started = os.clock()
	local outcome: any = nil
	local done = false
	local thread = task.spawn(function()
		local ok, e = xpcall(test.run, errorHandler, t)
		outcome = { ok = ok, err = e }
		done = true
	end)
	local deadline = started + timeout
	while not done and os.clock() < deadline do
		task.wait(0.05)
	end
	local elapsed = os.clock() - started

	local result: any = { id = id, suite = suiteName, name = test.name, ok = false }
	if not done then
		pcall(task.cancel, thread)
		result.detail = ("timed out after %.1fs"):format(timeout)
		if #state.log > 0 then
			result.detail ..= " — last log: " .. state.log[#state.log]
		end
	elseif outcome.ok then
		result.ok = true
	else
		local e = outcome.err
		if typeof(e) == "table" and e.__bsTestSkip ~= nil then
			result.ok = true
			result.skipped = true
			result.detail = tostring(e.__bsTestSkip)
		elseif typeof(e) == "table" and e.__bsTestFail ~= nil then
			result.detail = tostring(e.__bsTestFail)
		elseif typeof(e) == "table" and e.__bsTestError ~= nil then
			result.detail = "error: " .. tostring(e.__bsTestError)
		else
			result.detail = "error: " .. tostring(e)
		end
	end

	local problems = self:_teardown(state, function(line)
		table.insert(state.log, line)
	end)
	if #problems > 0 and result.ok and not result.skipped then
		result.ok = false
		result.detail = "teardown failed: " .. problems[1]
	end
	self._tap = nil
	result.ms = math.floor(elapsed * 1000 + 0.5)
	if #state.log > 0 then result.log = state.log end
	return result
end

-- ─────────────────────────────────────────────────────────────────────
-- the public entry points
-- ─────────────────────────────────────────────────────────────────────
local function emptyReport(): any
	return { passed = 0, failed = 0, skipped = 0, ms = 0, results = {} }
end

function TestRunner:run(filter: string?, onProgress: ((any) -> ())?): any
	local why = self:_refusal()
	if why then
		local report = emptyReport()
		report.failed = 1
		report.refused = why
		report.results = { { id = "Runner/refused", suite = "Runner", name = "refused", ok = false, ms = 0, detail = why } }
		print("[Tests] refused: " .. why)
		return report
	end

	self._running = true
	local report = emptyReport()
	report.filter = filter
	report.running = true
	self._last = report
	local started = os.clock()

	self.resetLog = {}
	report.resetLog = self.resetLog
	pcall(function() self:_baseline() end)
	local ok, err = pcall(function()
		local suites, loadErrors = self:_load()
		local queue = {}
		for _, e in ipairs(loadErrors) do
			if TestRunner._matches(filter, e.suite, "(load)") or TestRunner._matches(filter, e.suite, "") then
				table.insert(report.results, {
					id = e.suite .. "/(load)", suite = e.suite, name = "(load)", ok = false, ms = 0, detail = e.detail,
				})
				report.failed += 1
			end
		end
		for _, s in ipairs(suites) do
			for _, test in ipairs(s.tests) do
				if TestRunner._matches(filter, s.suite, test.name) then
					table.insert(queue, { suite = s.suite, test = test })
				end
			end
		end
		report.total = #queue + #report.results
		if #queue == 0 and #report.results == 0 then
			report.failed = 1
			table.insert(report.results, {
				id = "Runner/filter", suite = "Runner", name = "filter", ok = false, ms = 0,
				detail = "no test matches " .. fmt(filter),
			})
		end
		print(("[Tests] running %d test(s)%s"):format(#queue, filter and (" matching " .. fmt(filter)) or ""))

		local lastSuite: string? = nil
		for _, q in ipairs(queue) do
			-- FLAKES (2026-10-22): the fuller reset where one suite hands over to the next
			if lastSuite ~= nil and q.suite ~= lastSuite then
				local okR, fixed = pcall(function() return self:_suiteReset() end)
				for _, f in ipairs(if okR then fixed else { "errored: " .. tostring(fixed) }) do
					table.insert(self.resetLog, ("(%s -> %s) suite reset: %s"):format(lastSuite, q.suite, f))
				end
				task.wait(0.3)
			end
			lastSuite = q.suite
			local r = self:_runOne(q.suite, q.test)
			table.insert(report.results, r)
			if r.skipped then
				report.skipped += 1
			elseif r.ok then
				report.passed += 1
			else
				report.failed += 1
			end
			if onProgress then
				local pok, perr = pcall(onProgress, r)
				if not pok then warn("[Tests] onProgress errored: " .. tostring(perr)) end
			end
		end
	end)
	if not ok then
		report.failed += 1
		table.insert(report.results, {
			id = "Runner/crash", suite = "Runner", name = "crash", ok = false, ms = 0, detail = tostring(err),
		})
	end

	report.ms = math.floor((os.clock() - started) * 1000 + 0.5)
	report.running = nil
	self._running = false
	self._current = nil
	self._tap = nil

	print(("[Tests] %d passed, %d failed, %d skipped in %.1fs")
		:format(report.passed, report.failed, report.skipped, report.ms / 1000))
	for _, r in ipairs(report.results) do
		if not r.ok then
			warn(("[Tests]   FAIL %s — %s"):format(r.id, tostring(r.detail)))
		end
	end
	return report
end

-- Background run for callers that cannot hold a yielding call open.
function TestRunner:start(filter: string?): string
	local why = self:_refusal()
	if why then return "refused: " .. why end
	task.spawn(function()
		self:run(filter)
	end)
	return "started" .. (if filter then " " .. fmt(filter) else "")
end

function TestRunner:report(): any
	return self._last
end

-- The last report as one string: what a poll through BS_Debug wants.
function TestRunner:summary(): string
	local r = self._last
	if not r then return "no run yet" end
	local lines = {}
	if r.running then
		table.insert(lines, ("RUNNING %s — %d/%s done (%d passed, %d failed, %d skipped)")
			:format(tostring(self._current), #r.results, tostring(r.total or "?"), r.passed, r.failed, r.skipped))
	else
		table.insert(lines, ("%d passed, %d failed, %d skipped in %.1fs")
			:format(r.passed, r.failed, r.skipped, (r.ms or 0) / 1000))
	end
	for _, res in ipairs(r.results) do
		local tag = if res.skipped then "SKIP" elseif res.ok then "ok  " else "FAIL"
		local line = ("%s %s (%dms)"):format(tag, res.id, res.ms or 0)
		if res.detail and (not res.ok or res.skipped) then line ..= " — " .. res.detail end
		table.insert(lines, line)
	end
	-- FLAKES (2026-10-22): what the resets had to put right, so a leak is never hidden
	if not r.running and r.resetLog and #r.resetLog > 0 then
		table.insert(lines, ("RESET LOG (%d):"):format(#r.resetLog))
		for _, f in ipairs(r.resetLog) do table.insert(lines, "  " .. f) end
	end
	return table.concat(lines, "\n")
end

return TestRunner
