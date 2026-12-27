--!nonstrict
--[[
	Sounds (2026-10-04) — the owner's sound bank and every place it is wired,
	measured on the real Sound instances in the Play session:

	  bank      every soundboard name is in Config.SOUND_BANK; every
	            SOUND_USE name resolves; trims fit the files; the weighted
	            picks (peel slip, the chimp) land near their weights
	  api       SoundBank: global / positional / at a point, the trim
	            (PlaybackRegion), the fade, duration, looped-with-a-gap,
	            stop by name, exclusive, untrimmed, a 0 id, and nothing left
	            behind in Workspace or SoundService
	  wiring    each event fired for real: the right sound, on the right
	            thing, playing, trimmed as the bank says, stopped / faded
	            when it should be, and gone after

	2026-10-05 (the owner: "sounds seem like they're coming from random
	places"): bank sounds are GLOBAL unless the bank says positional (the
	desk phone, the forklift). `where` is now only the logged SOURCE; the
	checks below read h.source for "whose sound", and every test ends by
	checking no bank Sound was parented under a BasePart / Attachment
	without opting in. Personal sounds (liquidation, slip, body drops) are
	in the owner's PlayerGui; everyone else gets a quieter copy in theirs.

	The client-side wirings (FACEPLATE's SEND and post, REPLY ALL, A's
	texts, a purchase, the boss music slot, the background music and its
	ducking) are measured through the client probe (BS_AudioProbe), not here.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SB = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundBank")) :: any

local function playedSince(name: string, since: number): { any }
	local out = {}
	for _, h in ipairs(SB.history()) do
		if h.name == name and h.at >= since then table.insert(out, h) end
	end
	return out
end

local function waitPlayed(t, name: string, since: number, timeout: number?): any
	return t.waitFor(function() return SB.lastPlay(name, since) end, timeout or 5, name .. " never played")
end

-- the live Sound of a name started after `since`
local function liveSound(name: string): Sound?
	for _, l in ipairs(SB.live(name)) do
		if l.sound.Parent then return l.sound end
	end
	return nil
end

local function checkRegion(t, s: Sound, name: string)
	local a, b = SB.trimOf(SB.def(name))
	if a then
		t.assert(s.PlaybackRegionsEnabled, name .. ": not trimmed")
		t.near(s.PlaybackRegion.Min, a, 0.001, name .. " region start")
		t.near(s.PlaybackRegion.Max, b, 0.001, name .. " region stop")
	else
		t.assert(not s.PlaybackRegionsEnabled, name .. ": trimmed but the bank has no trim")
	end
end

local function playing(s: Sound): boolean
	return s.Playing or s.IsPlaying
end

-- nothing of the bank's left anywhere (`timeout` for the last fades)
local function settle(t, timeout: number?, except: { [string]: boolean }?)
	t.waitFor(function()
		for _, s in ipairs(SB.allInstances()) do
			if not (except and except[s:GetAttribute("BSBank")]) then return false end
		end
		return true
	end, timeout or 8, "bank sounds left behind")
	local f = workspace:FindFirstChild("BS_BankSounds")
	t.assert(not f or #f:GetChildren() == 0, "the global sound folder is not empty")
	for _, a in ipairs(workspace.Terrain:GetChildren()) do
		t.assert(a.Name ~= "BS_SoundAt", "a point sound's Attachment was left in Terrain")
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local pg = p:FindFirstChildOfClass("PlayerGui")
		local pf = pg and pg:FindFirstChild("BS_BankSounds")
		t.assert(not pf or #pf:GetChildren() == 0, p.Name .. "'s personal sound folder is not empty")
	end
	-- 2026-10-05: nothing went 3D that did not opt in (the bank's
	-- `positional`, or opts.positional)
	for _, h in ipairs(SB.history()) do
		if h.server and h.positional then
			local d = SB.def(h.name)
			t.assert(h.optIn or (d and d.positional), h.name .. " was positional without opting in: " .. tostring(h.parent))
		end
	end
end

-- the sound came from `inst` (the `where` it was played for)
local function underOf(h: any, inst: Instance): boolean
	return h and type(h.source) == "string" and string.find(h.source, inst:GetFullName(), 1, true) == 1
end

-- played with no 3D: in the global folder, or (personal) a PlayerGui
local function isGlobal(h: any): boolean
	return h ~= nil and not h.positional and type(h.parent) == "string"
		and (string.find(h.parent, "Workspace.BS_BankSounds", 1, true) == 1 or string.find(h.parent, ".PlayerGui.BS_BankSounds", 1, true) ~= nil)
end

-- a personal sound: in the owner's PlayerGui, full volume
local function isPersonalFor(h: any, plr: Player): boolean
	return h ~= nil and h.personal == "personal" and h.owner == plr.Name and not h.positional
		and string.find(h.parent, plr:GetFullName() .. ".PlayerGui.BS_BankSounds", 1, true) == 1
end

return {
	suite = "Sounds",
	order = 96,
	tests = {
		{
			name = "the bank: every soundboard row, every wiring resolves, trims fit, slots are silent",
			run = function(t)
				local C = t.Config
				local bank = C.SOUND_BANK
				t.assert(type(bank) == "table", "no SOUND_BANK")
				local n = 0
				for _, name in ipairs(C.SOUND_BOARD) do
					t.assert(bank[name], "soundboard row not in the bank: " .. name)
					n += 1
				end
				t.assert(n >= 38, "soundboard rows: " .. n)
				for name, d in pairs(bank) do
					t.assert(type(d.where) == "string" and #d.where > 0, name .. ": no `where`")
					local a, b = SB.trimOf(d)
					if a then
						t.assert(a >= 0 and b > a, name .. ": bad trim")
						if (d.length or 0) > 0 then t.assert(b <= d.length + 0.01, name .. ": the trim runs past the file") end
					end
				end
				local function check(key, v)
					if type(v) == "string" then
						t.assert(bank[v], ("SOUND_USE.%s -> %s is not in the bank"):format(key, v))
						t.assert(v ~= "rihanna-rude-boy", "the commercial song is wired: " .. key)
					elseif type(v) == "table" and type(v[1]) == "table" then
						for _, row in ipairs(v) do check(key, row[1]) end
					end
				end
				for key, v in pairs(C.SOUND_USE) do check(key, v) end
				-- SOUNDS (2026-10-18): BOSS_MUSIC, the lift music and the typing are filled
				-- with Creator Store audio (docs/SOUNDS_2026-10-18.md); BGM stays a slot
				t.assert((bank.BOSS_MUSIC.id or 0) > 0, "BOSS_MUSIC has no id")
				t.eq(bank.BGM.id, 0, "BGM is a slot")
				t.eq(C.SOUND_USE.GG_EZ, "gg-ez", "GG_EZ")
				t.eq(C.SOUND_USE.ELEVATOR_RIDE, "elevator-music", "the lift music")
				t.eq(C.SOUND_USE.FACEPLATE_TYPING, "typing", "the typing")
				t.eq(C.SOUNDS.SNEEZE_ID, bank.sneeze.id, "SNEEZE_ID")
				t.eq(C.DESK_CALLS.RING_SOUND, bank["ringing-phone"].id, "RING_SOUND")
				t.eq(C.MECHANICS.VERA.SONG_ID, bank["verity-greeting"].id, "VERA.SONG_ID")
				t.assert(C.BODIES.SNEEZE.PEAK > 0 and C.BODIES.SNEEZE.PEAK < bank.sneeze.length, "SNEEZE.PEAK")
				-- the war drums never on the boss
				t.assert(C.SOUND_USE.BOSS_MUSIC ~= "war-drums", "war drums on the boss")
				-- the picks
				local peel, chimp = {}, {}
				for _ = 1, 2000 do
					local p = SB.use("PEEL_SLIP")
					peel[p] = (peel[p] or 0) + 1
					local c = SB.use("CHIMP")
					chimp[c] = (chimp[c] or 0) + 1
				end
				t.log(("peel: ouch %d, ouch-oof %d, bark-fart %d / chimp: drumroll %d, war-drums %d"):format(
					peel.ouch or 0, peel["ouch-oof"] or 0, peel["bark-fart"] or 0, chimp.drumroll or 0, chimp["war-drums"] or 0))
				t.near((peel["bark-fart"] or 0) / 2000, 0.2, 0.04, "the bark-fart is the rare one")
				t.near((chimp["war-drums"] or 0) / 2000, 0.25, 0.04, "the war drums about 1 in 4")
			end,
		},
		{
			name = "SoundBank: global, positional, a point, trim, fade, duration, a looped gap, stop, exclusive, nothing left",
			timeout = 40,
			run = function(t)
				local part = Instance.new("Part")
				part.Name = "BS_SoundTestPart"
				part.Anchored = true
				part.CanCollide = false
				part.Transparency = 1
				part.Position = Vector3.new(0, 20, 0)
				part.Parent = workspace
				t.cleanup(function() part:Destroy() end)
				t.cleanup(function() SB.stopAll() end)
				local group = SoundService:FindFirstChild("BS_SFX")
				t.assert(group and group:IsA("SoundGroup"), "no BS_SFX group")

				-- global
				local g = SB.play("woosh")
				t.assert(g, "woosh did not play")
				t.eq(g.Parent and g.Parent.Name, "BS_BankSounds", "global parent")
				t.eq(g.Parent.Parent, workspace, "the server's global sounds are in Workspace")
				t.eq(g.SoundGroup, group, "not in the SFX group")
				t.assert(playing(g), "not playing")
				t.waitFor(function() return g.Parent == nil end, 1.5, "woosh not cleaned up")

				-- a `where` alone is only the source: still global (2026-10-05)
				local g2 = SB.play("woosh", part)
				t.eq(g2.Parent and g2.Parent.Name, "BS_BankSounds", "a where without positional went 3D")
				t.assert(not g2:FindFirstAncestorWhichIsA("BasePart"), "under a part")
				t.eq(SB.lastPlay("woosh").source, part:GetFullName(), "the source is logged")
				SB.stop(g2, 0)
				-- every bank sound, played at a part: on the part only if the bank says so
				for name, d in pairs(t.Config.SOUND_BANK) do
					if (tonumber(d.id) or 0) > 0 and (tonumber(d.length) or 0) > 0 then
						local x = SB.play(name, part, { volume = 0 })
						if x then
							local onPart = x:FindFirstAncestorWhichIsA("BasePart") ~= nil
							t.eq(onPart, d.positional == true, name .. ": on a part")
							if onPart then
								t.assert(x.RollOffMinDistance >= 30, name .. ": positional but faint past " .. x.RollOffMinDistance)
							end
							SB.stop(x, 0)
						end
					end
				end
				-- a personal sound: the owner's PlayerGui, full; nothing in Workspace
				local me = Players:GetPlayers()[1]
				if me then
					local ps = SB.play("woosh", nil, { personal = "personal", owner = me })
					t.assert(ps and ps.Parent and ps.Parent.Parent == me:FindFirstChildOfClass("PlayerGui"), "personal: not in the owner's PlayerGui")
					local lp = SB.lastPlay("woosh")
					t.eq(lp.copies, #Players:GetPlayers() - 1, "a quieter copy for each other player")
					for _, l in ipairs(SB.live("woosh")) do
						for _, c in ipairs(l.copies) do
							t.near(c.Volume, ps.Volume * t.Config.SOUND_PLAY.OTHERS, 0.01, "the others' copy volume")
						end
					end
					SB.stop(ps, 0)
					local pr = SB.play("woosh", nil, { personal = "private", owner = me })
					t.eq(SB.lastPlay("woosh").copies, 0, "a private sound reached others")
					SB.stop(pr, 0)
				end

				-- positional (opted in), trimmed, faded
				local th = SB.play("thud-impact", part, { positional = true })
				t.eq(th.Parent, part, "positional parent")
				checkRegion(t, th, "thud-impact")
				t.eq(th.RollOffMaxDistance, 70, "range")
				t.eq(th.RollOffMinDistance, t.Config.SOUND_PLAY.NEAR, "near")
				local v0 = th.Volume
				t.wait(1.05)   -- inside the 0.3 s fade (1.2 trim - 0.3)
				t.assert(th.Parent == nil or th.Volume < v0 - 0.05, ("not fading: %.2f of %.2f"):format(th.Volume, v0))
				t.waitFor(function() return th.Parent == nil end, 1.2, "thud not cleaned up")

				-- at a point
				local cam = SB.play("camera", Vector3.new(4, 9, 4), { positional = true })
				local at = cam.Parent
				t.assert(at and at:IsA("Attachment") and at.Parent == workspace.Terrain, "a point sound is not on an Attachment in Terrain")
				t.near((at.WorldPosition - Vector3.new(4, 9, 4)).Magnitude, 0, 0.01, "point")
				t.waitFor(function() return cam.Parent == nil and at.Parent == nil end, 2, "the point sound or its Attachment stayed")

				-- duration: cut, with the bank's fade
				local mark = os.clock()
				local l = SB.play("larp-song", nil, { duration = 2 })
				t.wait(1.0)
				local gain = (t.Config.AUDIO_GAIN and t.Config.AUDIO_GAIN.SFX) or 1
				t.assert(l.Parent and l.Volume < SB.def("larp-song").volume * gain - 0.05, "larp not fading at 1 s of a 2 s play")
				t.waitFor(function() return l.Parent == nil end, 2, "larp with duration 2 still here")
				t.near(os.clock() - mark, 2, 0.4, "duration")

				-- looped with a gap
				local sm = SB.play("smoke-detector", nil, { duration = 3.2 })
				checkRegion(t, sm, "smoke-detector")
				local sawOn, sawOff, starts, was = false, false, 0, false
				local t0 = os.clock()
				while os.clock() - t0 < 2.6 and sm.Parent do
					local p = playing(sm)
					if p then sawOn = true else sawOff = true end
					if p and not was then starts += 1 end
					was = p
					task.wait(0.03)
				end
				t.log(("smoke detector: %d starts in 2.6 s"):format(starts))
				t.assert(sawOn and sawOff and starts >= 2, "the alarm does not loop with a gap")
				t.waitFor(function() return sm.Parent == nil end, 2, "the looped alarm outlived its duration")

				-- looped until stopped by name
				local fk = SB.play("forklift", part)
				t.assert(fk.Looped, "forklift not looped")
				t.eq(fk.Parent, part, "the forklift opts in: positional")
				t.wait(0.4)
				SB.stop("forklift", 0.2)
				t.waitFor(function() return fk.Parent == nil end, 1, "stop by name")

				-- exclusive
				local a = SB.play("mog-song", nil, { exclusive = "T" })
				local b = SB.play("larp-song", nil, { exclusive = "T" })
				t.waitFor(function() return a.Parent == nil end, 1, "exclusive did not stop the first")
				t.assert(b.Parent and playing(b), "the second stopped too")
				SB.stop(b, 0)
				t.eq(b.Parent, nil, "stop(sound, 0)")

				-- untrimmed (the soundboard), a silent slot
				local u = SB.play("thud-impact", nil, { untrimmed = true })
				t.assert(not u.PlaybackRegionsEnabled, "untrimmed is trimmed")
				SB.stop(u, 0)
				t.eq(SB.play("BGM"), nil, "a 0 id played")
				t.eq(SB.play("no such sound"), nil, "an unknown name played")
				settle(t, 3)
			end,
		},
		{
			name = "the sneeze: the sound on the sneezer, the blast on its PEAK, a thud as the desk lands",
			slow = true,
			timeout = 60,
			run = function(t)
				local b = t.needService("bodies")
				local sp = t.needService("setPieces")
				local plr, char, root = t.needCharacter()
				t.startRun()
				local desks = sp:_desks()
				if #desks == 0 then t.skip("no desks") end
				local top = desks[1].top
				local stand = top.Position + top.CFrame.LookVector * (top.Size.Z / 2 + 2.2)
				stand = Vector3.new(stand.X, root.Position.Y, stand.Z)
				root.CFrame = CFrame.lookAt(stand, Vector3.new(top.Position.X, stand.Y, top.Position.Z))
				t.wait(0.8)
				local mark = os.clock()
				local e = b:sneeze(plr)
				t.assert(e and e.sound, "no sneeze sound")
				local h = SB.lastPlay("sneeze", mark)
				t.assert(h and underOf(h, char:FindFirstChild("Head")), "the sneeze is not the sneezer's: " .. tostring(h and h.source))
				t.assert(isGlobal(h) and not h.personal, "the sneeze is not global: " .. tostring(h.parent))
				local peak = t.Config.BODIES.SNEEZE.PEAK
				t.log(("blast %.2f s after the sound (PEAK %.2f)"):format(e.blowAt - e.soundAt, peak))
				t.near(e.blowAt - e.soundAt, peak, 0.12, "the blast is not on the peak")
				local srec = b.sneezeRec
				if srec and srec.flips and #srec.flips > 0 then
					t.waitFor(function() return e.flipDone end, 5, "the flip never finished")
					t.assert(e.landSound, "the desk landed silently")
					local land = SB.lastPlay("thud-impact", mark)
					t.assert(land, "no thud logged")
					t.log(("the desk landed %.2f s after the blast"):format(e.landAt - e.blowAt))
				else
					t.log("no desk flipped on this sneeze")
				end
				t.bell()
				b:tidySneeze()
				settle(t, 6)
			end,
		},
		{
			name = "a liquidation: the record scratch, then BULLET TIME's swoosh, then the oof as the body drops",
			slow = true,
			timeout = 60,
			run = function(t)
				local b = t.needService("bodies")
				local plr, char = t.needCharacter()
				t.startRun()
				local mark = os.clock()
				t.assert(b:liquidate(plr, { net = -4200, pctOnMargin = -100, liquidated = true }), "liquidate refused")
				local sc = waitPlayed(t, "record-scratch", mark, 2)
				local sw = waitPlayed(t, "slow-swoosh", mark, 3)
				local lead = t.Config.SOUND_USE.SCRATCH_LEAD
				t.log(("scratch -> swoosh %.2f s (lead %.2f)"):format(sw.at - sc.at, lead))
				t.assert(sw.at - sc.at >= lead - 0.05, "BULLET TIME did not wait for the scratch")
				t.assert(underOf(sc, char) and underOf(sw, char), "not the liquidated player's")
				t.assert(isPersonalFor(sc, plr) and isPersonalFor(sw, plr), "not personal to them: " .. tostring(sc.parent))
				local swS = liveSound("slow-swoosh")
				if swS then t.assert(playing(swS), "the swoosh is not playing") end
				local d = waitPlayed(t, "roblox-death", mark, 8)
				t.log(("the oof %.2f s after the swoosh"):format(d.at - sw.at))
				t.assert(d.at - sw.at >= t.Config.BODIES.BULLET_TIME.SECONDS - 0.1, "the oof came before the ragdoll")
				t.eq(d.region and d.region[1], 0.45, "the oof's trim")
				t.assert(isPersonalFor(d, plr), "the oof is not personal: " .. tostring(d.parent))
				t.assert(b:isRagdolled(plr), "not ragdolled when the oof played")
				b:clearAll()
				t.bell()
				settle(t, 6)
			end,
		},
		{
			name = "a body on the floor: the crawl's drop and a put-down thud",
			timeout = 30,
			run = function(t)
				local b = t.needService("bodies")
				local plr, char = t.needCharacter()
				t.startRun()
				local mark = os.clock()
				t.assert(b:crawl(plr, 6), "crawl refused")
				local h = waitPlayed(t, "thud-impact", mark, 2)
				t.assert(underOf(h, char), "the crawl's thud is not theirs")
				t.assert(isPersonalFor(h, plr), "the crawl's thud is not personal")
				-- a put-down, the carry's own path
				local rec = b.crawls[plr.Name]
				rec.carry = { saved = {}, wasPS = false }
				local m2 = os.clock()
				b:_putDown(rec)
				waitPlayed(t, "thud-impact", m2, 2)
				b:endCrawl(plr)
				t.bell()
				settle(t, 4)
			end,
		},
		{
			name = "a banana peel: ouch / ouch-oof / the rare one, on the one who slipped",
			timeout = 30,
			run = function(t)
				local sp = t.needService("setPieces")
				local b = t.needService("bodies")
				local plr, char, root = t.needCharacter()
				t.startRun()
				-- a clear patch of floor near them (the peel needs one)
				local peel = nil
				for r = 4, 12, 4 do
					for k = 0, 7 do
						local a = k * math.pi / 4
						local at = root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * r
						peel = sp:_peel(Vector3.new(at.X, 0, at.Z), 0)
						if peel then break end
					end
					if peel then break end
				end
				t.assert(peel, "no clear floor for a peel")
				local mark = os.clock()
				sp:slipOnPeel(plr, peel)
				local got = sp.lastPeelSlip and sp.lastPeelSlip.sound
				t.assert(got == "ouch" or got == "ouch-oof" or got == "bark-fart", "slip sound: " .. tostring(got))
				local h = SB.lastPlay(got, mark)
				t.assert(h and underOf(h, char), "not theirs")
				t.assert(isPersonalFor(h, plr), "the slip is not personal: " .. tostring(h.parent))
				local s = liveSound(got)
				if s then checkRegion(t, s, got) end
				t.log("slipped to " .. got)
				b:clearAll()
				t.bell()
				settle(t, 4)
			end,
		},
		{
			name = "the desk phone: the owner's ring, trimmed, twice and a pause, in the SFX group; silent when answered",
			timeout = 30,
			run = function(t)
				local it = t.needService("interact")
				t.startRun()
				t.assert(it:phoneCount() > 0, "no phones")
				it:setPhoneRinging(1, true)
				t.cleanup(function() it:setPhoneRinging(1, false) end)
				local ph = it.phones[1]
				local ring = ph.handset:FindFirstChild("BS_Ring")
				t.assert(ring, "no ring")
				t.eq(ring.SoundId, "rbxassetid://" .. t.Config.SOUND_BANK["ringing-phone"].id, "the id")
				checkRegion(t, ring, "ringing-phone")
				t.eq(ring.SoundGroup, SoundService:FindFirstChild("BS_SFX"), "the SFX group")
				-- 2026-10-05: kept positional (which desk), never faint
				t.eq(ring.RollOffMode, Enum.RollOffMode.InverseTapered, "roll-off")
				t.eq(ring.RollOffMinDistance, t.Config.SOUND_BANK["ringing-phone"].near, "near")
				-- one cycle: starts and the silence after
				local starts, was, quietFrom, longestQuiet = 0, false, nil, 0
				local t0 = os.clock()
				while os.clock() - t0 < 7 do
					local p = playing(ring)
					if p and not was then starts += 1 end
					if not p then
						quietFrom = quietFrom or os.clock()
						longestQuiet = math.max(longestQuiet, os.clock() - quietFrom)
					else
						quietFrom = nil
					end
					was = p
					task.wait(0.03)
				end
				t.log(("%d rings in 7 s, longest silence %.2f s"):format(starts, longestQuiet))
				t.assert(starts >= 2 and starts <= 3, "not twice per cycle: " .. starts)
				t.near(longestQuiet, t.Config.DESK_CALLS.RING_PAUSE, 0.35, "the pause")
				it:setPhoneRinging(1, false)
				t.wait(0.1)
				t.assert(not playing(ring), "still ringing after it stopped")
			end,
		},
		{
			name = "the chimp: a drumroll (or the war drums) on him as he comes out of the lift",
			slow = true,
			timeout = 50,
			run = function(t)
				local sp = t.needService("setPieces")
				t.startRun()
				local mark = os.clock()
				sp:chimp(false, 8)
				local run = sp.chimpRuns[#sp.chimpRuns]
				t.assert(run, "no chimp")
				t.waitFor(function() return run.sound end, 6, "no drums")
				t.assert(run.sound == "drumroll" or run.sound == "war-drums", "drums: " .. tostring(run.sound))
				local h = SB.lastPlay(run.sound, mark)
				t.assert(h and underOf(h, run.model), "the drums are not the chimp's: " .. tostring(h and h.source))
				t.assert(isGlobal(h), "the drums are not global: " .. tostring(h.parent))
				local s = liveSound(run.sound)
				t.assert(s and playing(s), "not playing")
				checkRegion(t, s, run.sound)
				t.log(("%s, %s"):format(run.sound, h.parent))
				t.waitFor(function() return s.Parent == nil end, 8, "the drums did not end")
				t.bell()
				settle(t, 8)
			end,
		},
		{
			name = "another mango: walk-up music stopped before his line; the line with his bubble; three laughs",
			slow = true,
			timeout = 150,
			run = function(t)
				local s = t.needService("setPieces")
				t.needCharacter()
				t.startRun()
				local mark = os.clock()
				t.assert(s:anotherMango(), "refused")
				local rec = s.mangoRec
				t.waitFor(function() return rec.mog end, 40, "no walk-up music")
				local mog = rec.mog
				t.assert(playing(mog), "the mog song is not playing")
				checkRegion(t, mog, "mog-song")
				local mh = SB.lastPlay("mog-song", mark)
				t.assert(rec.intern and underOf(mh, rec.intern), "the music is not the intern's")
				t.assert(isGlobal(mh) and not mog:FindFirstAncestorWhichIsA("BasePart"), "the music is not global")
				t.waitFor(function() return rec.lineAt end, 80, "he never said it")
				t.eq(mog.Parent, nil, "the music was still on at his line")
				t.assert(rec.mogStoppedAt == nil or rec.mogStoppedAt <= rec.lineAt, "stopped after the line")
				t.assert(rec.lineSound, "no line sound")
				local line = SB.lastPlay("get-another-mango", mark)
				t.assert(line and underOf(line, rec.intern), "the line is not his")
				t.assert(isGlobal(line), "the line is not global")
				t.eq(line.region and line.region[2], t.Config.SOUND_BANK["get-another-mango"].stop, "the line's trim")
				local said = t.waitFor(function()
					for _, e in ipairs(s.sayLog or {}) do
						if e.at >= mark and e.text == t.Config.OFFICE_COMEDY.MANGO.ASK then return e.at end
					end
					return nil
				end, 2, "no bubble")
				t.log(("bubble %.2f s after the line's sound"):format(said - rec.lineAt))
				t.near(said - rec.lineAt, t.Config.SOUND_USE.MANGO_BUBBLE_AT, 0.12, "the bubble is not on the line")
				t.waitFor(function() return rec.laughing end, 6, "nobody laughed")
				t.wait(t.Config.SOUND_USE.MANGO_LAUGH_AT[3] + 0.5)
				t.eq(rec.laughSounds, 3, "laughs")
				local laughs = playedSince("crowd-laughter", rec.laughStart - 0.05)
				t.eq(#laughs, 3, "laugh plays")
				local parents, speeds = {}, {}
				for i, h in ipairs(laughs) do
					parents[h.source] = true
					t.assert(isGlobal(h), "a laugh is not global")
					speeds[("%.3f"):format(h.speed)] = true
					t.near(h.at - rec.laughStart, t.Config.SOUND_USE.MANGO_LAUGH_AT[i], 0.25, "laugh " .. i .. " timing")
				end
				local np, ns = 0, 0
				for _ in pairs(parents) do np += 1 end
				for _ in pairs(speeds) do ns += 1 end
				t.log(("%d laughs on %d NPCs at %d pitches"):format(#laughs, np, ns))
				t.assert(np >= math.min(3, rec.laughers), "the laughs are not on different NPCs")
				t.assert(ns >= 2, "the laughs are all one pitch")
				t.bell()
				settle(t, 8)
			end,
		},
		{
			name = "grr mondays: a camera sound on each of the bear's flashes",
			slow = true,
			timeout = 90,
			run = function(t)
				local s = t.needService("setPieces")
				local plr = t.needCharacter()
				t.startRun()
				local mark = os.clock()
				t.assert(s:grrMondays(plr) == plr, "refused")
				local rec = s.grrRec
				t.waitFor(function() return rec.photographed >= 2 end, 60, "the bear never took both photos")
				t.eq(rec.flashSounds, 2, "camera sounds")
				local cams = playedSince("camera", mark)
				t.eq(#cams, 2, "camera plays")
				t.assert(rec.photographer and underOf(cams[1], rec.photographer), "not the bear's phone")
				t.assert(isGlobal(cams[1]), "the camera is not global")
				t.bell()
				settle(t, 6)
			end,
		},
		{
			name = "fire drill: the alarm from the ceiling, looping with a gap, gone when the drill ends",
			slow = true,
			timeout = 120,
			run = function(t)
				local s = t.needService("setPieces")
				t.needCharacter()
				t.startRun()
				t.assert(s:fireDrill({ grace = 1, seconds = 6 }), "the drill refused")
				local rec = s.drillRec
				local alarm = rec.alarm
				t.assert(alarm, "no alarm")
				-- 2026-10-05: the alarm is everywhere (global), not a point
				t.eq(alarm.Parent, workspace:FindFirstChild("BS_BankSounds"), "the alarm is not global")
				checkRegion(t, alarm, "smoke-detector")
				local starts, was = 0, false
				local t0 = os.clock()
				while os.clock() - t0 < 2.5 and alarm.Parent do
					local p = playing(alarm)
					if p and not was then starts += 1 end
					was = p
					task.wait(0.03)
				end
				t.assert(starts >= 2, "the alarm does not loop: " .. starts)
				t.waitFor(function() return rec.ended end, 100, "the drill never ended")
				t.waitFor(function() return alarm.Parent == nil end, 1.5, "the alarm outlived the drill")
				for _, e in ipairs(rec.carryLog) do
					if e.dropped then t.assert(e.dropSound, "a silent put-down") end
				end
				t.bell()
				settle(t, 5)
			end,
		},
		{
			name = "the HR meeting (PROPOSED): what a good boy, from HR, as the sticker goes on",
			slow = true,
			timeout = 120,
			run = function(t)
				local s = t.needService("setPieces")
				local plr = t.needCharacter()
				t.startRun()
				local mark = os.clock()
				t.eq(s:hrMeeting(plr, { seconds = 7 }), plr, "the meeting refused")
				local rec = s.hrRec
				t.waitFor(function() return rec.sticker end, 90, "no sticker")
				t.assert(rec.stickerSound, "the sticker went on in silence")
				local h = SB.lastPlay("what-a-good-boy", mark)
				-- 2026-10-05: private (the glass room: nobody else can hear)
				t.assert(h and not h.positional and h.personal == "private" and h.owner == plr.Name, "not private to them")
				t.eq(h.copies, 0, "others heard the HR room")
				t.assert(not string.find(h.source, plr.Name, 1, true), "it came from the player, not HR")
				t.bell()
				settle(t, 5)
			end,
		},
		{
			name = "the money pile: the forklift's beeper while it drives and tips, off when he climbs down",
			slow = true,
			timeout = 80,
			run = function(t)
				local spec = t.needService("spectacle")
				t.startRun()
				t.assert(spec:moneyPile(), "moneyPile refused")
				local pile = spec.pile
				local eng = pile.engine
				t.assert(eng and playing(eng) and eng.Looped, "no running forklift")
				t.assert(eng:IsDescendantOf(pile.model), "the beeper is not on the forklift (it opts in to positional)")
				t.assert(eng.RollOffMinDistance >= 30, "the beeper is faint past " .. eng.RollOffMinDistance)
				t.wait(3)
				t.assert(eng.Parent and playing(eng), "the beeper stopped while it drove")
				t.waitFor(function() return pile.engineOffAt end, 60, "the engine never went off")
				t.waitFor(function() return eng.Parent == nil end, 1.2, "the beeper outlived the drive")
				t.bell()
				settle(t, 4)
			end,
		},
		{
			name = "the group photo: a camera sound on the flash",
			slow = true,
			timeout = 40,
			run = function(t)
				local spec = t.needService("spectacle")
				t.needCharacter()
				t.startRun()
				local mark = os.clock()
				t.assert(spec:groupPhoto(true), "groupPhoto refused")
				local rec = spec.photo
				t.waitFor(function() return rec.flashSound ~= nil end, 15, "no flash")
				t.assert(rec.flashSound, "the flash was silent")
				local h = SB.lastPlay("camera", mark)
				t.assert(h and isGlobal(h), "the camera is not global")
				t.waitFor(function() return spec.photo == nil end, 15, "the photo never finished")
				settle(t, 4)
			end,
		},
		{
			name = "the stunts: the SNAP's music and wooshes, the GLOW UP, the LARP song cut and one at a time, the belt, the pump, the burn",
			slow = true,
			timeout = 200,
			run = function(t)
				t.needStudio("Stunts:devFire")
				local st = t.needService("stunts")
				local plr = t.needCharacter()
				local name = plr.Name
				local function fire(id)
					t.startRun()
					local msg = st:devFire(name, id, nil, false)
					t.assert(string.find(msg, "fired", 1, true), id .. ": " .. msg)
				end
				-- THE SNAP
				fire("SNAP")
				local snap = st.snaps[name]
				t.assert(snap.mog and playing(snap.mog), "no rise music")
				checkRegion(t, snap.mog, "mog-song")
				t.assert(isGlobal(SB.lastPlay("mog-song")), "the rise music is not global")
				t.waitFor(function() return snap.snapsDone >= 4 end, 16, "four snaps")
				t.eq(snap.wooshes, 4, "a woosh per outfit")
				t.bell()
				settle(t, 3)
				-- THE GLOW UP
				fire("GLOW_UP")
				local g = st.stuntSoundLog[name]
				t.assert(g and g.id == "GLOW_UP" and g.mog and g.aura, "glow up: mog / aura")
				local aura = liveSound("fairy-dust")
				t.assert(aura and playing(aura), "the aura is not playing")
				checkRegion(t, aura, "fairy-dust")
				t.bell()
				settle(t, 3)
				-- THE SCREENSHOT: the LARP song cut to 7 s
				fire("SCREENSHOT")
				local larp = liveSound("larp-song")
				t.assert(larp and playing(larp), "no larp song")
				t.assert(st.stuntSoundLog[name].larp, "not logged")
				local t0 = os.clock()
				-- one at a time: THE EDIT's song replaces it
				t.wait(1)
				local msg = st:devFire(name, "THE_EDIT", nil, false)
				t.assert(string.find(msg, "fired", 1, true), "THE_EDIT: " .. msg)
				t.waitFor(function() return larp.Parent == nil end, 0.8, "two LARP songs at once")
				t.eq(#SB.live("larp-song"), 1, "one larp song")
				local edit = liveSound("larp-song")
				t.waitFor(function() return edit.Parent == nil end, 11, "THE EDIT's song never ended")
				t.log(("THE EDIT's song lasted %.1f s"):format(os.clock() - t0 - 1))
				t.bell()
				settle(t, 3)
				-- a SCREENSHOT alone: gone at its 7 s
				fire("SCREENSHOT")
				local sc = liveSound("larp-song")
				local s0 = os.clock()
				t.waitFor(function() return sc.Parent == nil end, 9, "the screenshot's song outran it")
				t.near(os.clock() - s0, 7, 0.5, "cut to the screenshot")
				t.bell()
				settle(t, 3)
				-- THE MONEY BELT: the song, then the cash register on the last stack
				fire("MONEY_BELT")
				local belt = st.belts[name]
				t.assert(st.stuntSoundLog[name].larp, "no larp under the belt")
				t.waitFor(function() return belt.lastSound ~= nil end, 50, "the last stack never landed")
				t.assert(belt.lastSound, "the last stack was silent")
				t.bell()
				settle(t, 3)
				-- THE PUMP: the horn at the top
				fire("THE_PUMP")
				local pump = st.pumps[name]
				t.waitFor(function() return pump.hornSound ~= nil end, 35, "it never dumped")
				t.assert(pump.hornSound, "no horn at the peak")
				t.bell()
				settle(t, 3)
				-- THE BURN: the song, and the siren with the ladder
				fire("THE_BURN")
				local burn = st.burns[name]
				t.assert(st.stuntSoundLog[name].larp, "no larp under the burn")
				t.waitFor(function() return burn.siren ~= nil end, 15, "no siren")
				checkRegion(t, burn.siren, "siren-whorn")
				t.assert(playing(burn.siren), "the siren is not playing")
				t.bell()
				t.waitFor(function() return #SB.live("larp-song") == 0 end, 1, "the bell left the larp song on")
				settle(t, 8)
			end,
		},
		{
			name = "mechanics: GG FRICKING EZ said out loud; the chest-thump clip under the chant and the emote",
			slow = true,
			timeout = 60,
			run = function(t)
				local m = t.needService("mechanics")
				local plr = t.needCharacter()
				t.startRun()
				-- SAY IT
				m.ggSaid[plr.Name] = nil
				m:_ggMaybeOffer(plr.Name, { net = m:bigWin(), position = { openedBy = plr.Name } })
				local o = m.offers[plr.Name]
				t.assert(o, "no offer")
				local mark = os.clock()
				local ok = m:ggSay(plr, o.token)
				t.assert(ok, "SAY IT refused")
				local h = SB.lastPlay("gg-ez", mark)
				t.assert(h and not h.positional, "GG EZ is not global")
				t.assert(m.ggSound and playing(m.ggSound), "GG EZ not playing")
				-- the chant (no mentor: from the middle of the floor)
				local m2 = os.clock()
				task.spawn(function() m:startChant(true) end)
				local c = t.waitFor(function() return m.chant and m.chant.clip and m.chant end, 4, "no chest-thump clip")
				local ch = SB.lastPlay("chest-thump", m2)
				t.eq(ch.duration, t.Config.MECHANICS.CHANT.MENTOR_SECONDS, "the clip is not cut to the chant")
				checkRegion(t, c.clip, "chest-thump")
				t.assert(isGlobal(ch), "the chant's clip is not global")
				-- the emote
				m:devGrantChant(plr, true)
				t.cleanup(function() m:devGrantChant(plr, false) end)
				local m3 = os.clock()
				local okE = m:emote(plr, "CHEST_THUMP")
				t.assert(okE, "the emote refused")
				local em = m.emoting[plr.Name]
				t.assert(em and em.clip, "no clip under the emote")
				t.eq(SB.lastPlay("chest-thump", m3).duration, t.Config.MECHANICS.CHANT.EMOTE_SECONDS, "the emote's clip length")
				t.waitFor(function() return em.clip.Parent == nil end, t.Config.MECHANICS.CHANT.EMOTE_SECONDS + 1, "the emote's clip outlived it")
				t.bell()
				settle(t, 8)
			end,
		},
	},
}
