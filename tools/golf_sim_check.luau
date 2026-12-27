-- lune run tools/golf_sim_check.luau [scale]
-- MINI GOLF (2026-10-16): THE BACK NINE's pure sim (src/shared/GolfCourse.luau)
-- checked without Roblox: design §7 tests 1-15 at full counts (500 determinism
-- strokes, 10,000 leak strokes). The checks live in src/server/Dev/GolfChecks.luau;
-- the Studio suite Dev/Tests/Golf runs the same ones at smaller counts.
-- Also prints the sweep her tuning wants: the ace rate per hole and the pit's clear window.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local G = luau.load(fs.readFile("src/shared/GolfCourse.luau"), { debugName = "GolfCourse" })()
local Checks = luau.load(fs.readFile("src/server/Dev/GolfChecks.luau"), { debugName = "GolfChecks" })()

local scale = tonumber(process.args[1]) or 1

local fails, total = 0, 0
local function shim(name)
	local t = {}
	local bad = 0
	function t.fail(msg)
		bad += 1
		if bad <= 5 then print(("  FAIL %s"):format(tostring(msg))) end
		error("__fail__")
	end
	function t.assert(c, msg)
		if not c then
			bad += 1
			if bad <= 5 then print(("  FAIL %s"):format(tostring(msg))) end
		end
	end
	function t.eq(a, b, msg)
		if a ~= b then
			bad += 1
			if bad <= 5 then print(("  FAIL %s: got %s, want %s"):format(tostring(msg), tostring(a), tostring(b))) end
		end
	end
	function t.near(a, b, tol, msg)
		if typeof(a) ~= "number" or math.abs(a - b) > tol then
			bad += 1
			if bad <= 5 then print(("  FAIL %s: got %s, want %s +- %s"):format(tostring(msg), tostring(a), tostring(b), tostring(tol))) end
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
	local t = shim(c.name)
	local t0 = os.clock()
	local ok, err = pcall(c.run, G, t, scale)
	if not ok and not tostring(err):find("__fail__") then
		print(("  ERROR %s"):format(tostring(err)))
		t.assert(false, "errored")
	end
	local bad = t.count()
	if bad > 0 then fails += 1 end
	print(("%s %s  (%.1fs%s)"):format(if bad == 0 then "ok  " else "FAIL", c.name, os.clock() - t0,
		if bad > 5 then (", %d failures"):format(bad) else ""))
end

-- the sweep for her: how often a random stroke from the tee aces each hole
print("\nsweep: ace rate from the tee spots, aim within 12 deg of the cup, p 20..100%, 12 phases")
for i = 1, 5 do
	local h = G.HOLES[i]
	local n, aces, pit, blocked = 0, 0, 0, 0
	for _, spot in ipairs(G.teeSpots(i)) do
		local base = G.yawOf(h.cup[1] - spot[1], h.cup[2] - spot[2])
		for da = -12, 12, 3 do
			for p = 0.2, 1.0001, 0.05 do
				for ph = 0, 11 do
					local res = G.simulate(i, spot, base + math.rad(da), G.speed(p), 1760000000 + ph * 0.5, n)
					n += 1
					if res.outcome == "IN" then aces += 1 end
					if res.outcome == "PIT" then pit += 1 end
					for _, e in ipairs(res.ev) do
						if e.kind == "blade" or e.kind == "door" or e.kind == "chair" or e.kind == "loopfail" then
							blocked += 1
							break
						end
					end
				end
			end
		end
	end
	print(("  hole %d %-20s par %d  aces %5.1f%%  obstacle %5.1f%%  pit %5.1f%%  (%d strokes)"):format(
		i, h.name, h.par, aces / n * 100, blocked / n * 100, pit / n * 100, n))
end

print(("\n%d/%d checks passed"):format(total - fails, total))
if fails > 0 then process.exit(1) end
