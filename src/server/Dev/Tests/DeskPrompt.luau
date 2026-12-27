--!nonstrict
--[[
	DeskPrompt — PC or FLIP THE DESK, by where you look (2026-10-11).

	The owner: "you have to look to the ceiling to interact with your PC
	because flip the desk takes over ... anywhere from -25 to 90 degrees
	gives the PC menu; anywhere below -25 degrees (looking down) gives flip
	the desk." The rule is InteractDefs.deskPromptFor (pure);
	TradingTerminal.client only applies it while both prompts are in reach.

	  rule      level, up, and exactly the threshold are the PC; anything
	            below is the flip; a NaN pitch is the PC (the harmless one)
	  knob      the default threshold is Config.DESK_LOOK_DOWN_DEG (-25),
	            and an explicit threshold wins over it
	  pitch     InteractDefs.pitchOf turns a look vector into degrees
	            (level 0, up +90, down -90, a zero vector 0)

	No world, no players: runs anywhere, in milliseconds.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function defs()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("InteractDefs"))
end

return {
	suite = "DeskPrompt",
	order = 62,
	tests = {
		{
			name = "level and up is the PC, looking down past the knob is the flip",
			run = function(t)
				local D = defs()
				t.eq(D.deskPromptFor(0), "PC", "straight ahead")
				t.eq(D.deskPromptFor(90), "PC", "straight up")
				t.eq(D.deskPromptFor(-10), "PC", "a little down (the default third-person camera)")
				t.eq(D.deskPromptFor(-25), "PC", "exactly the threshold: the PC wins ties")
				t.eq(D.deskPromptFor(-25.01), "FLIP", "just past it")
				t.eq(D.deskPromptFor(-60), "FLIP", "looking at the desk top")
				t.eq(D.deskPromptFor(-90), "FLIP", "straight down")
				t.eq(D.deskPromptFor(0 / 0), "PC", "NaN is the PC")
			end,
		},
		{
			name = "the threshold is Config.DESK_LOOK_DOWN_DEG, and an explicit one wins",
			run = function(t)
				local D = defs()
				t.eq(t.Config.DESK_LOOK_DOWN_DEG, -25, "the owner's estimate")
				t.eq(D.deskPromptFor(-30, -40), "PC", "-30 with a -40 threshold")
				t.eq(D.deskPromptFor(-30, -20), "FLIP", "-30 with a -20 threshold")
				local was = t.Config.DESK_LOOK_DOWN_DEG
				t.cleanup(function() t.Config.DESK_LOOK_DOWN_DEG = was end)
				t.Config.DESK_LOOK_DOWN_DEG = -45
				t.eq(D.deskPromptFor(-30), "PC", "the knob moved to -45: -30 is the PC")
				t.eq(D.deskPromptFor(-50), "FLIP", "and -50 the flip")
			end,
		},
		{
			name = "pitchOf: a look vector in degrees",
			run = function(t)
				local D = defs()
				t.near(D.pitchOf(Vector3.new(0, 0, -1)), 0, 1e-6, "level")
				t.near(D.pitchOf(Vector3.new(0, 1, 0)), 90, 1e-6, "up")
				t.near(D.pitchOf(Vector3.new(0, -1, 0)), -90, 1e-6, "down")
				t.near(D.pitchOf(Vector3.new(0, -1, -1)), -45, 1e-4, "45 down, not unit length")
				t.eq(D.pitchOf(Vector3.zero), 0, "a zero vector")
				local look = (CFrame.Angles(math.rad(-30), 0, 0)).LookVector
				t.near(D.pitchOf(look), -30, 1e-3, "a camera pitched 30 down")
				t.eq(D.deskPromptFor(D.pitchOf(look)), "FLIP", "which is the flip")
			end,
		},
	},
}
