-- lune run tools/papertoss_check.luau
-- PAPER TOSS (2026-10-22): shared/PaperToss's pure maths checked without
-- Roblox (the wind, the green, the roll, the hold, the target, the flight,
-- the luck, the placement against GolfCourse's survey). The checks live in
-- src/server/Dev/PaperTossChecks.luau; the Studio suite Dev/Tests/PaperToss
-- runs the same ones. Also prints the release windows she will feel.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local P = luau.load(fs.readFile("src/shared/PaperToss.luau"), { debugName = "PaperToss" })()
local G = luau.load(fs.readFile("src/shared/GolfCourse.luau"), { debugName = "GolfCourse" })()
local Checks = luau.load(fs.readFile("src/server/Dev/PaperTossChecks.luau"), { debugName = "PaperTossChecks" })()

local fails, total = 0, 0
local function shim()
	local t = {}
	local bad = 0
	local function miss(msg)
		bad += 1
		if bad <= 5 then print(("  FAIL %s"):format(tostring(msg))) end
	end
	function t.assert(c, msg)
		if not c then miss(msg) end
	end
	function t.eq(a, b, msg)
		if a ~= b then miss(("%s: got %s, want %s"):format(tostring(msg), tostring(a), tostring(b))) end
	end
	function t.near(a, b, tol, msg)
		if typeof(a) ~= "number" or math.abs(a - b) > tol then
			miss(("%s: got %s, want %s +- %s"):format(tostring(msg), tostring(a), tostring(b), tostring(tol)))
		end
	end
	function t.log(...)
		print("  " .. table.concat({ ... }, " "))
	end
	function t.count() return bad end
	return t
end

for _, c in ipairs(Checks.list) do
	total += 1
	local t = shim()
	local t0 = os.clock()
	local ok, err = pcall(c.run, t, P, G)
	if not ok then
		print(("  ERROR %s"):format(tostring(err)))
		t.assert(false, "errored")
	end
	local bad = t.count()
	if bad > 0 then fails += 1 end
	print(("%s %s  (%.2fs%s)"):format(if bad == 0 then "ok  " else "FAIL", c.name, os.clock() - t0,
		if bad > 5 then (", %d failures"):format(bad) else ""))
end

-- the feel: the green's middle and width, from the desk to each bin, calm and FAN 3
print("\nthe windows (ms either side of the green's middle; the middle as % of the meter)")
local mt = P.meter()
local D = P.DESK
for _, b in ipairs(P.BINS) do
	local d = math.sqrt((b.x - D.x) ^ 2 + (b.z - D.z) ^ 2)
	local row = {}
	for _, w in ipairs({ { "calm", 0, 0 }, { "head 3", -3, 0 }, { "tail 3", 3, 0 }, { "cross 3", 0, 3 } }) do
		table.insert(row, ("%s %d%% +-%dms"):format(w[1], math.floor(P.greenAt(w[2]) / mt * 100 + 0.5),
			math.floor(P.greenHalf(d, w[3]) * 1000 + 0.5)))
	end
	print(("  %-16s %5.1f studs   %s"):format(b.name, d, table.concat(row, "   ")))
end

print(("\n%d/%d checks passed"):format(total - fails, total))
if fails > 0 then process.exit(1) end
