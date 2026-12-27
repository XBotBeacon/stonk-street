--!nonstrict
--[[
	WorldLooks — OCT6 F3b (2026-10-06): the owner's playtest, world looks.

	  * THINGS TO SAY's page reads as paper edge to edge: nothing in front of
	    it (the batch-12 backing board leaned the wrong way and covered the
	    bottom half — 12.png), and its SurfaceGui page is opaque paper.
	  * the raccoon, once batch F3b is imported, is the rebuilt animal:
	    soles on the floor, nose foremost, stout (well under the old 1.6).

	The cash counter's display and the quota board are CLIENT surfaces
	(Interact.client / WallDisplays.client): they cannot be reached from
	here. ISSUES.md lists what to measure by hand in the Client datamodel.

	    hook:Invoke("tests", "start", "WorldLooks")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function sp(t) return t.needService("setPieces") end

return {
	suite = "WorldLooks",
	order = 96,
	tests = {
		{
			name = "things to say: the whole page is paper and nothing covers it",
			slow = true,
			timeout = 60,
			run = function(t)
				local s = sp(t)
				t.needCharacter()
				t.startRun()
				t.fortuneLand("THINGS_TO_SAY")
				local rec = t.waitFor(function() return s.mentorRec end, 3, "the row set nothing up")
				local chart = rec.chart
				t.assert(chart and chart.Parent, "no flipchart")
				local pad = chart:FindFirstChild("TTS_Pad", true) :: BasePart
				t.assert(pad, "no TTS_Pad")
				-- the page itself: an opaque paper Frame over the whole face
				local g = pad:FindFirstChildOfClass("SurfaceGui")
				t.assert(g and g.Face == Enum.NormalId.Front, "the page's SurfaceGui is not on the pad's front")
				local root = g:FindFirstChildOfClass("Frame")
				t.assert(root and root.BackgroundTransparency == 0, "the page is not an opaque Frame")
				t.assert(root.Size == UDim2.fromScale(1, 1), "the page Frame does not fill the face")
				local c = root.BackgroundColor3
				t.assert(math.min(c.R, c.G, c.B) > 0.85, "the page is not paper-white: " .. tostring(c))
				-- the backing board (mesh): parallel to the pad, behind it
				local board = chart:FindFirstChild("TTS_EaselBoard", true)
				if board and board:IsA("BasePart") then
					local sz, cf = board.Size, board.CFrame
					local ax = cf.RightVector
					local thin = sz.X
					if sz.Y < thin then thin, ax = sz.Y, cf.UpVector end
					if sz.Z < thin then thin, ax = sz.Z, cf.LookVector end
					local dot = math.abs(ax:Dot(pad.CFrame.LookVector))
					t.log(("board thin axis . pad normal = %.4f; board centre in pad space %s"):format(dot,
						tostring(pad.CFrame:PointToObjectSpace(board.Position))))
					t.assert(dot > math.cos(math.rad(2)), "the backing board is not parallel to the page")
					local z = pad.CFrame:PointToObjectSpace(board.Position).Z
					t.assert(z - thin / 2 >= pad.Size.Z / 2 - 0.005, ("the board's front is in front of the pad's back (z %.3f)"):format(z))
				end
				-- 15 rays from just in front of the page, square onto it: the
				-- first thing each hits in the chart must be the pad
				local inc = RaycastParams.new()
				inc.FilterType = Enum.RaycastFilterType.Include
				inc.FilterDescendantsInstances = { chart }
				local blocked = {}
				for ix = -2, 2 do
					for iy = -1, 1 do
						local at = pad.CFrame * CFrame.new(ix * pad.Size.X * 0.2, iy * pad.Size.Y * 0.4, -pad.Size.Z / 2)
						local from = at.Position + pad.CFrame.LookVector * 1.5
						local hit = workspace:Raycast(from, -pad.CFrame.LookVector * 1.6, inc)
						if not hit or hit.Instance ~= pad then
							table.insert(blocked, ("(%d,%d) %s"):format(ix, iy, hit and hit.Instance.Name or "nothing"))
						end
					end
				end
				t.assert(#blocked == 0, "the page is covered at: " .. table.concat(blocked, "; "))
			end,
		},
		{
			name = "the raccoon (batch F3b): stout, soles on the floor, nose first",
			run = function(t)
				local PropMesh = require(ReplicatedStorage.Shared.PropMesh)
				local tpl = PropMesh.template("RCN_Raccoon")
				if not (tpl and tpl:FindFirstChild("RCN_Muzzle", true)) then
					t.log("PropLibrary.RCN_Raccoon is still the batch-12 raccoon: import batch F3b (130012012804448)")
					t.assert(false, "batch F3b is not imported")
				end
				local s = sp(t)
				local m = s.buildRaccoon()
				t.cleanup(function() m:Destroy() end)
				t.assert(m:FindFirstChild("RCN_Body", true), "no RCN_Body (the SHOO prompt hangs on it)")
				local lo, hi, front = math.huge, -math.huge, math.huge
				local frontName = ""
				for _, p in ipairs(PropMesh.parts(m)) do
					local pos = m:GetPivot():PointToObjectSpace(p.Position)
					lo = math.min(lo, pos.Y - p.Size.Y / 2)
					hi = math.max(hi, pos.Y + p.Size.Y / 2)
					if pos.Z < front then front, frontName = pos.Z, p.Name end
				end
				t.log(("raccoon: soles %.3f, top %.3f, foremost %s at z %.3f"):format(lo, hi, frontName, front))
				t.near(lo, 0, 0.03, "the raccoon's soles")
				t.assert(hi - lo < 1.2, "taller than a stout raccoon: " .. (hi - lo))
				t.assert(frontName == "RCN_Nose", "the nose is not foremost (" .. frontName .. ")")
			end,
		},
	},
}
