--!strict
--[[
	Pranks — things that happen TO the players.

	The owner, 2026-09-30: "Generate more ideas — like we have people in poop
	stained undies, come on. There are so many funny things we can do, let us
	do it. You are not using your ideas!"

	So this is the service that puts people in things. Nothing here touches
	Bank, Heat, Trade or a price. It dresses players (NpcFactory.applyCostume),
	ties a balloon to one, and asks SetPieces for a goblin. Deadpan banners say
	who; the situation is the joke.

	── THE PRANKS ───────────────────────────────────────────────────────
	  Colour rows (Config.PRANKS rows, Fortune rolls them, QUIET: Fortune draws
	  the telegraph, this service draws the land banner because it knows who):
	    CASUAL FRIDAY     everybody, in a random one of CASUAL_KINDS, for
	                      CASUAL_SECONDS. Since 2026-09-30 that is only
	                      POOP_UNDIES (the owner: "casual friday should be the
	                      underwear with poop stains"): the trousers come off.
	                      "IT IS CASUAL FRIDAY" / "It is Tuesday." (the real
	                      weekday; on an actual Friday the blurb gives up)
	    THE TAIL          CAT_TAIL on somebody until the bell. The banner goes to
	                      everybody EXCEPT them. Alone, they get "NOTHING IS
	                      WRONG WITH YOUR BACK".
	    CLOWN SHOES       CLOWN_FEET on somebody until the bell.
	    LAUNDRY DAY       POOP_UNDIES on somebody until the bell.
	    THE GOBLIN        an intern, dressed as a goblin (and scaled back to
	                      intern height), climbs the bull and stays till the
	                      bell — SetPieces:bullSitter with a dress callback.
	    DEMOTED           (ours) somebody is shrunk to intern size, with the
	                      interns' too-big head, for DEMOTED_SECONDS. "Effective
	                      immediately. The pay is the same."
	    LONG AND NARROW   (2026-10-02, the month's long-and-narrow shape memes;
	                      no country is named) somebody is made very tall and
	                      very thin (STRETCHED) for LONG_NARROW_SECONDS. "They
	                      came in like that."
	    THE PYJAMAS       (OCT6 F6, the owner's pyjama bottoms) somebody's
	                      trousers are their pyjamas till the bell. "They
	                      said they were working from home."
	    CASUAL FRIDAY's pool is the owner's costume list since OCT6 F6
	                      (Config.PRANKS.CASUAL_KINDS): poop undies, the dino,
	                      the crash-test dummy, the fat cartoon, the kitten,
	                      the spider, the skeleton, the bat suit.
	    THE BALLOON       (ours) a gold foil balloon on a string tied to
	                      somebody's hand: SORRY FOR YOUR LOSS. It goes to the
	                      worst day on the floor if anybody is down. "Nobody has
	                      died."
	  Not rows — decided at the bell from the day's per-player P&L (Round's
	  dayTrades, through a provider) and put on MORNING_DELAY after the next
	  opening bell, for that whole day:
	    THE DEBRIEF CHAIN the day's biggest loser (net < 0) wears POOP_CHAIN.
	                      Never solo: alone you are both the best and the worst.
	    THE BIG HEAD      (ours) the day's biggest winner (net > 0) wears
	                      BIG_HEAD. Solo too: a good day is a good day.
	  Trade-driven:
	    LIQUIDATION FACE  a liquidated player's head becomes UGLY_FACE (MEME_HEAD
	                      one time in four) until their next profitable close or
	                      the bell. A toast to them alone: YOU LOOK HOW THAT FELT.

	── COSTUMES STACK ──────────────────────────────────────────────────
	A player can be in the chain, the shoes and the ugly face at once.
	applyCostume saves the description it found and its restore puts that
	back, so restores must run newest-first: taking one off from the middle
	takes off everything above it, takes it off, and puts the ones above back
	on (fresh restores). Every change to one player's stack runs under that
	player's lock, because every step yields. Identity is the USERNAME; the
	stack also remembers the character it was built on, and a different
	character (a respawn) means a fresh, empty stack — the new body was never
	dressed. Leaving drops the stack. The bell and the end of a run take
	everything off.

	── WIRED BY MAIN AS ─────────────────────────────────────────────────
	    local pranks = Pranks.new()
	    fortune:onEvent(function(p) pranks:onFortune(p) end)
	    trade:onClosed(function(c) pranks:onTradeClosed(c) end)
	    round phase listener -> pranks:onPhase(phase, payload)
	    pranks:setDayResultsProvider(function() -> { [username]: net } end)
	    pranks:setBullSitterHandler(function(dress) return setPieces:bullSitter(dress) end)
	    pranks:setBusyProvider(function(username) -> boolean end)   -- the trousers victim
	    pranks:start()
	Studio/dev: pranks:devFire(id, username?) -> string, pranks:clearAll()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
-- BLENDER 17 (2026-10-16): the foil balloon's mesh skin; nil = the Parts ball
local PropMesh: any = (function()
	local ok, mod = pcall(function() return require(Shared:WaitForChild("PropMesh", 5) :: ModuleScript) end)
	return if ok then mod else nil
end)()
local Config = require(Shared.Config) :: any
local Remotes = require(Shared.Remotes) :: any
local Names = require(Shared.Names) :: any
-- NpcFactory depends on no service; its costume half is plain functions
local NpcFactory = require(script.Parent:WaitForChild("NpcFactory")) :: any

local PR = Config.PRANKS or {}
local PHASE = Config.PHASE

local FOLDER = "BrokeStreet_Pranks"
local GOLD = Color3.fromRGB(245, 179, 1)
local GOLD_DEEP = Color3.fromRGB(168, 122, 4)

local function num(v: any, default: number): number
	local n = tonumber(v)
	return if n then n else default
end

-- the prank each colour row starts, by its id
local ROWS = {
	FORTUNE_PRANK_CASUAL_FRIDAY = "CASUAL_FRIDAY",
	FORTUNE_PRANK_TAIL = "TAIL",
	FORTUNE_PRANK_CLOWN_SHOES = "CLOWN_SHOES",
	FORTUNE_PRANK_LAUNDRY_DAY = "LAUNDRY_DAY",
	FORTUNE_PRANK_GOBLIN_BULL = "GOBLIN_BULL",
	FORTUNE_PRANK_DEMOTED = "DEMOTED",
	FORTUNE_PRANK_BALLOON = "BALLOON",
	-- EVENTS BATCH (2026-10-02)
	FORTUNE_PRANK_LONG_NARROW = "LONG_NARROW",
	-- OCT6 F6: the owner's pyjama trousers
	FORTUNE_PRANK_PYJAMAS = "PYJAMAS",
}

-- every prank by id, for devFire and the dev panel
local IDS = { "CASUAL_FRIDAY", "TAIL", "CLOWN_SHOES", "LAUNDRY_DAY", "GOBLIN_BULL", "DEMOTED", "BALLOON",
	"CHAIN", "BIG_HEAD", "FACE", "LONG_NARROW", "PYJAMAS" }

type Layer = { kind: string, source: string, restore: (() -> boolean)?, at: number }
type Stack = { char: Model?, layers: { Layer } }

local Pranks = {}
Pranks.__index = Pranks
Pranks.IDS = IDS

function Pranks.new()
	local self = setmetatable({}, Pranks)
	self.market = Remotes.get("MarketEvent")
	self.rng = (function() local ok, r = pcall(function() return (require(script.Parent:FindFirstChild("EventDirector") :: any) :: any).seeded("Pranks") end) return if ok and r then r else Random.new() end)() -- 2026-10-05: seeded per service, never constant
	self.trading = false
	self.dayToken = 0
	self.stacks = {} :: { [string]: Stack }
	self.locks = {} :: { [string]: boolean }
	self.faces = {} :: { [string]: boolean }
	self.balloons = {} :: { [string]: Model }
	self.chainFor = nil :: string?
	self.bigHeadFor = nil :: string?
	self.goblin = nil :: any
	-- what the tests read back
	self.bannerLog = {} :: { any }
	self.toastLog = {} :: { any }
	self.fired = {} :: { any }
	self.dayResultsProvider = nil :: (() -> { [string]: number })?
	self.bullSitterHandler = nil :: ((((Model) -> ())?) -> boolean?)?
	self.busyProvider = nil :: ((string) -> boolean)?
	return self
end

function Pranks:setDayResultsProvider(fn: () -> { [string]: number })
	self.dayResultsProvider = fn
end

function Pranks:setBullSitterHandler(fn: (((Model) -> ())?) -> boolean?)
	self.bullSitterHandler = fn
end

-- true for a player another scene already has hold of (the trousers victim)
function Pranks:setBusyProvider(fn: (string) -> boolean)
	self.busyProvider = fn
end

--[[
	OCT6 F6: the live instance, for scenes in other services that put a
	costume on a player and must stack with the pranks (THE HR MEETING's
	cape, THE GLOW UP's cape): Pranks.live:wear(plr, kind, source) and
	:take(name, source). Main's instance claims it in start(); the bell's
	clearAll takes those off with everything else.
]]
Pranks.live = nil :: any

function Pranks:start()
	Pranks.live = self   -- OCT6 F6
	local function watch(plr: Player)
		plr.CharacterAdded:Connect(function(char)
			-- a new body was never dressed: the old stack goes with the old body
			local st = self.stacks[plr.Name]
			if st and st.char ~= char then
				self.stacks[plr.Name] = nil
				self.faces[plr.Name] = nil
			end
			local b = self.balloons[plr.Name]
			if b then
				b:Destroy()
				self.balloons[plr.Name] = nil
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, plr in ipairs(Players:GetPlayers()) do watch(plr) end
	Players.PlayerRemoving:Connect(function(plr)
		self.stacks[plr.Name] = nil
		self.faces[plr.Name] = nil
		local b = self.balloons[plr.Name]
		if b then b:Destroy() end
		self.balloons[plr.Name] = nil
		if self.chainFor == plr.Name then self.chainFor = nil end
		if self.bigHeadFor == plr.Name then self.bigHeadFor = nil end
	end)
end

-- ═════════════════════════════════════════════════════════════════════
-- the stack
-- ═════════════════════════════════════════════════════════════════════
function Pranks:_locked(name: string, fn: () -> ())
	while self.locks[name] do task.wait() end
	self.locks[name] = true
	local ok, err = pcall(fn)
	self.locks[name] = nil
	if not ok then warn("[Pranks] " .. name .. ": " .. tostring(err)) end
end

function Pranks:_stack(plr: Player): Stack
	local st = self.stacks[plr.Name]
	if not st or st.char ~= plr.Character then
		st = { char = plr.Character, layers = {} }
		self.stacks[plr.Name] = st
	end
	return st :: Stack
end

local function humanoidOf(plr: Player): Humanoid?
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then return hum end
	return nil
end

-- Put `kind` on `plr`, remembered under `source`. Yields. True if it is on.
function Pranks:wear(plr: Player, kind: string, source: string): boolean
	local on = false
	self:_locked(plr.Name, function()
		local hum = humanoidOf(plr)
		if not hum then return end
		local st = self:_stack(plr)
		for _, l in ipairs(st.layers) do
			if l.source == source then
				on = true
				return
			end
		end
		local restore = NpcFactory.applyCostume(hum, kind)
		if not restore then return end
		if plr.Character ~= st.char or self.stacks[plr.Name] ~= st then
			return   -- respawned or left while it went on
		end
		table.insert(st.layers, { kind = kind, source = source, restore = restore, at = os.clock() })
		on = true
	end)
	return on
end

-- Take off whatever `source` put on `name`. Yields. True if something came off.
function Pranks:take(name: string, source: string): boolean
	local took = false
	self:_locked(name, function()
		local st = self.stacks[name]
		if not st then return end
		local at = nil
		for i, l in ipairs(st.layers) do
			if l.source == source then at = i break end
		end
		if not at then return end
		local plr = Players:FindFirstChild(name) :: Player?
		local alive = plr ~= nil and plr.Character == st.char and st.char ~= nil and st.char.Parent ~= nil
		if not alive then
			table.remove(st.layers, at)
			took = true
			return
		end
		-- newest first, down to and including this one
		local above = {}
		for i = #st.layers, at, -1 do
			local l = st.layers[i]
			if l.restore then pcall(l.restore) end
			if i > at then table.insert(above, 1, l) end
			st.layers[i] = nil
		end
		took = true
		-- and the ones that were on top of it go back on, oldest first
		local hum = humanoidOf(plr :: Player)
		for _, l in ipairs(above) do
			if hum then
				local restore = NpcFactory.applyCostume(hum, l.kind)
				if restore then
					table.insert(st.layers, { kind = l.kind, source = l.source, restore = restore, at = l.at })
				end
			end
		end
	end)
	return took
end

-- Everything off everybody (the bell, the end of a run, a test). Yields.
function Pranks:clearAll(): number
	local n = 0
	local names = {}
	for name in pairs(self.stacks) do table.insert(names, name) end
	for _, name in ipairs(names) do
		self:_locked(name, function()
			local st = self.stacks[name]
			if not st then return end
			for i = #st.layers, 1, -1 do
				local l = st.layers[i]
				if l.restore then pcall(l.restore) end
				st.layers[i] = nil
				n += 1
			end
		end)
	end
	table.clear(self.faces)
	for name, b in pairs(self.balloons) do
		b:Destroy()
		self.balloons[name] = nil
		n += 1
	end
	return n
end

-- What `name` is wearing, oldest first, as "KIND@source" strings.
function Pranks:wearing(name: string): { string }
	local out = {}
	local st = self.stacks[name]
	for _, l in ipairs(st and st.layers or {}) do
		table.insert(out, l.kind .. "@" .. l.source)
	end
	return out
end

function Pranks:hasBalloon(name: string): boolean
	local b = self.balloons[name]
	return b ~= nil and b.Parent ~= nil
end

-- ═════════════════════════════════════════════════════════════════════
-- banners
-- ═════════════════════════════════════════════════════════════════════
function Pranks:_payload(id: string, label: string, text: string, blurb: string, who: string?): any
	return {
		phase = "land",
		id = "PRANK_" .. id,
		label = label,
		text = text,
		blurb = blurb,
		tint = "warn",
		source = "THE FIRM",
		tier = 0,
		hold = num(PR.BANNER_HOLD, 4.5),
		-- identity travels as the username; the text renders the display name
		who = who,
	}
end

-- To everybody, or to everybody except `except` (a username).
function Pranks:_banner(id: string, label: string, text: string, blurb: string, who: string?, except: string?)
	local p = self:_payload(id, label, text, blurb, who)
	local sent = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Name ~= except then
			self.market:FireClient(plr, p)
			table.insert(sent, plr.Name)
		end
	end
	table.insert(self.bannerLog, { at = os.clock(), id = p.id, text = text, blurb = blurb, to = sent, except = except })
	if #self.bannerLog > 40 then table.remove(self.bannerLog, 1) end
end

-- One line to one player (the toast strip under the top bar).
function Pranks:_toast(plr: Player, text: string)
	self.market:FireClient(plr, { phase = "toast", id = "PRANK_TOAST", text = text, hold = 3.6 })
	table.insert(self.toastLog, { at = os.clock(), to = plr.Name, text = text })
	if #self.toastLog > 40 then table.remove(self.toastLog, 1) end
end

function Pranks:_log(id: string, who: string?, note: string?)
	table.insert(self.fired, { at = os.clock(), id = id, who = who, note = note })
	if #self.fired > 60 then table.remove(self.fired, 1) end
end

-- ═════════════════════════════════════════════════════════════════════
-- who
-- ═════════════════════════════════════════════════════════════════════
function Pranks:_candidates(): { Player }
	local out = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local busy = false
		if self.busyProvider then
			local ok, res = pcall(self.busyProvider, plr.Name)
			busy = ok and res == true
		end
		if humanoidOf(plr) and not busy then table.insert(out, plr) end
	end
	return out
end

-- Somebody to prank: of the candidates, one of those wearing the least.
function Pranks:_victim(): Player?
	local pool = self:_candidates()
	if #pool == 0 then return nil end
	local least = math.huge
	for _, plr in ipairs(pool) do
		least = math.min(least, #self:wearing(plr.Name))
	end
	local best = {}
	for _, plr in ipairs(pool) do
		if #self:wearing(plr.Name) == least then table.insert(best, plr) end
	end
	return best[self.rng:NextInteger(1, #best)]
end

function Pranks:_results(): { [string]: number }
	if not self.dayResultsProvider then return {} end
	local ok, res = pcall(self.dayResultsProvider)
	return if ok and typeof(res) == "table" then res else {}
end

-- ═════════════════════════════════════════════════════════════════════
-- the pranks
-- ═════════════════════════════════════════════════════════════════════
local WEEKDAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }

function Pranks:casualFriday(seconds: number?): number
	local kinds = PR.CASUAL_KINDS or { "HOT_DOG", "HORSE", "FAT_SUIT", "UNICORN_CENTAUR", "GOBLIN" }
	local token = self.dayToken
	local today = WEEKDAYS[(os.date("!*t") :: any).wday] or "Tuesday"
	local blurb = if today == "Friday" then "It is, for once, actually Friday." else ("It is " .. today .. ".")
	self:_banner("CASUAL_FRIDAY", "THE DRESS CODE", "IT IS CASUAL FRIDAY", blurb)
	local dressed = 0
	local pool = self:_candidates()
	-- nobody in the same thing as the person next to them, while there are kinds to go round
	local bag = table.clone(kinds)
	for _, plr in ipairs(pool) do
		if #bag == 0 then bag = table.clone(kinds) end
		local kind = table.remove(bag, self.rng:NextInteger(1, #bag)) :: string
		task.spawn(function()
			if self:wear(plr, kind, "CASUAL_FRIDAY") then dressed += 1 end
		end)
	end
	self:_log("CASUAL_FRIDAY", nil, ("%d players"):format(#pool))
	local secs = seconds or num(PR.CASUAL_SECONDS, 45)
	task.delay(secs, function()
		if self.dayToken ~= token then return end
		for _, plr in ipairs(pool) do
			task.spawn(function() self:take(plr.Name, "CASUAL_FRIDAY") end)
		end
	end)
	return #pool
end

function Pranks:tail(target: Player?): Player?
	local plr = target or self:_victim()
	if not plr then return nil end
	task.spawn(function()
		if not self:wear(plr, "CAT_TAIL", "TAIL") then return end
		if #Players:GetPlayers() <= 1 then
			-- alone, there is nobody to not tell
			self:_banner("TAIL", "THE TAIL", "NOTHING IS WRONG WITH YOUR BACK", "Carry on.", plr.Name)
		else
			self:_banner("TAIL", "THE TAIL",
				("SOMEBODY HAS PINNED A TAIL ON %s"):format(Names.upperForUser(plr.Name)),
				"Do not tell them.", plr.Name, plr.Name)
		end
	end)
	self:_log("TAIL", plr.Name)
	return plr
end

function Pranks:clownShoes(target: Player?): Player?
	local plr = target or self:_victim()
	if not plr then return nil end
	task.spawn(function()
		if not self:wear(plr, "CLOWN_FEET", "CLOWN_SHOES") then return end
		self:_banner("CLOWN_SHOES", "THE SHOES",
			("%s'S SHOES HAVE ARRIVED"):format(Names.upperForUser(plr.Name)), "They were expensive.", plr.Name)
	end)
	self:_log("CLOWN_SHOES", plr.Name)
	return plr
end

function Pranks:laundryDay(target: Player?): Player?
	local plr = target or self:_victim()
	if not plr then return nil end
	task.spawn(function()
		if not self:wear(plr, "POOP_UNDIES", "LAUNDRY_DAY") then return end
		self:_banner("LAUNDRY_DAY", "LAUNDRY DAY",
			("%s HAS COME IN ON LAUNDRY DAY"):format(Names.upperForUser(plr.Name)),
			"Everybody is to act normal.", plr.Name)
	end)
	self:_log("LAUNDRY_DAY", plr.Name)
	return plr
end

-- OCT6 F6: THE PYJAMAS. The trousers come off and the owner's black and
-- white pyjama bottoms go on, till the bell.
function Pranks:pyjamas(target: Player?): Player?
	local plr = target or self:_victim()
	if not plr then return nil end
	task.spawn(function()
		if not self:wear(plr, "PYJAMAS", "PYJAMAS") then return end
		self:_banner("PYJAMAS", "THE DRESS CODE",
			("%s HAS COME IN IN THEIR PYJAMAS"):format(Names.upperForUser(plr.Name)),
			"They said they were working from home.", plr.Name)
	end)
	self:_log("PYJAMAS", plr.Name)
	return plr
end

-- OCT6 F6: any costume kind on a player, for the dev panel (source DEV_<KIND>)
function Pranks:devCostume(kind: string, username: string): string
	local plr = Players:FindFirstChild(username) :: Player?
	if not plr then return "refused: NOBODY CALLED " .. tostring(username) end
	if not NpcFactory.costume(kind) then return "refused: NO SUCH COSTUME " .. tostring(kind) end
	local ok = self:wear(plr, kind, "DEV_" .. kind)
	return if ok then ("fired %s on %s (TAKE IT ALL OFF, or the bell)"):format(kind, plr.Name)
		else "refused: it did not go on (an R6 body cannot wear layered clothes or a body bundle)"
end

function Pranks:demoted(target: Player?, seconds: number?): Player?
	local plr = target or self:_victim()
	if not plr then return nil end
	local token = self.dayToken
	local secs = seconds or num(PR.DEMOTED_SECONDS, 60)
	task.spawn(function()
		if not self:wear(plr, "SHRUNK", "DEMOTED") then return end
		self:_banner("DEMOTED", "HUMAN RESOURCES",
			("%s HAS BEEN DEMOTED TO INTERN"):format(Names.upperForUser(plr.Name)),
			"Effective immediately. The pay is the same.", plr.Name)
		task.wait(secs)
		if self.dayToken ~= token then return end
		if self:take(plr.Name, "DEMOTED") then
			self:_banner("DEMOTED_BACK", "HUMAN RESOURCES",
				("%s HAS BEEN PROMOTED BACK"):format(Names.upperForUser(plr.Name)),
				"There was a mix-up with the paperwork.", plr.Name)
		end
	end)
	self:_log("DEMOTED", plr.Name)
	return plr
end

-- LONG AND NARROW (2026-10-02). The shape memes, without the country: a
-- player comes in very tall and very thin, head the size it was.
function Pranks:longNarrow(target: Player?, seconds: number?): Player?
	local plr = target or self:_victim()
	if not plr then return nil end
	local token = self.dayToken
	local secs = seconds or num(PR.LONG_NARROW_SECONDS, 60)
	task.spawn(function()
		if not self:wear(plr, "STRETCHED", "LONG_NARROW") then return end
		self:_banner("LONG_NARROW", "THE SHAPE",
			("%s HAS COME IN LONG AND NARROW"):format(Names.upperForUser(plr.Name)),
			"They came in like that. Nobody is to mention it.", plr.Name)
		task.wait(secs)
		if self.dayToken ~= token then return end
		if self:take(plr.Name, "LONG_NARROW") then
			self:_banner("LONG_NARROW_BACK", "THE SHAPE",
				("%s IS BACK TO THE USUAL SHAPE"):format(Names.upperForUser(plr.Name)),
				"It was a phase.", plr.Name)
		end
	end)
	self:_log("LONG_NARROW", plr.Name)
	return plr
end

-- The goblin is SetPieces' intern on the bull, dressed on the way out of the
-- lift: the GOBLIN costume (head and body), then scaled back to the height he
-- came out at — the costume's description resets his scale (measured
-- 2.35 -> 3.68 studs on the catalog intern).
function Pranks:goblinBull(): boolean
	if not self.bullSitterHandler then return false end
	local rec = { dressed = false, model = nil :: Model? }
	self.goblin = rec
	local function dress(m: Model)
		local hum = m:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		local before = NpcFactory.bodyHeight(m)
		local restore = NpcFactory.applyCostume(hum, "GOBLIN")
		if not restore then return end
		-- back to the height he came out at, soles on the floor, hip height
		-- to match (measured in the world: see NpcFactory.fitHeight)
		if before > 0.2 then NpcFactory.fitHeight(m, before) end
		m:SetAttribute("Goblin", true)
		rec.dressed = true
		rec.model = m
	end
	local ok, started = pcall(self.bullSitterHandler, dress)
	if not ok or started == false then
		self.goblin = nil
		return false
	end
	self:_banner("GOBLIN_BULL", "THE BULL", "THERE IS A GOBLIN ON THE BULL", "It is an intern. Probably.")
	self:_log("GOBLIN_BULL", nil)
	return true
end

--[[
	THE BALLOON. A gold foil sphere on a string (a RopeConstraint from the
	player's right hand), held up by a VectorForce slightly more than its own
	weight, so it bobs over their shoulder wherever they go. Inert to
	everything: no collision, no queries, no touches, simulated by the
	server. The words float on it in a BillboardGui.
]]
function Pranks:_buildBalloon(plr: Player): Model?
	local char = plr.Character
	local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not char or not hand then return nil end
	local B = PR.BALLOON or {}
	local size = num(B.SIZE, 2.4)
	local length = num(B.LENGTH, 5.5)

	local folder = workspace:FindFirstChild(FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER
		folder.Parent = workspace
	end
	local model = Instance.new("Model")
	model.Name = "PRK_Balloon_" .. plr.Name
	model:SetAttribute("BSOwner", plr.Name)

	local ball = Instance.new("Part")
	ball.Name = "PRK_BalloonBody"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(size, size, size)
	ball.Color = GOLD
	ball.Material = Enum.Material.Foil
	ball.Reflectance = 0.25
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.CustomPhysicalProperties = PhysicalProperties.new(0.05, 0, 0, 1, 1)
	-- straight up in WORLD space: a seated player's hand is tilted forward
	ball.CFrame = CFrame.new(hand.Position + Vector3.new(0, length * 0.8, 0))
	ball.Parent = model

	local knot = Instance.new("Part")
	knot.Name = "PRK_BalloonKnot"
	knot.Size = Vector3.new(0.25, 0.25, 0.25)
	knot.Color = GOLD_DEEP
	knot.CanCollide = false
	knot.CanQuery = false
	knot.CanTouch = false
	knot.Massless = true
	knot.CFrame = ball.CFrame * CFrame.new(0, -size / 2, 0)
	knot.Parent = model
	local w = Instance.new("Weld")
	w.Part0 = ball
	w.Part1 = knot
	w.C0 = CFrame.new(0, -size / 2, 0)
	w.Parent = knot
	-- BLENDER 17 (2026-10-16): a round foil balloon (pleats, seam, ribbon).
	-- Welded and massless, so ball:GetMass() (the lift) and the rope are
	-- unchanged; the Parts ball and knot stay, invisible.
	if PropMesh then
		local ok, mesh = pcall(PropMesh.attach, "BLN_Balloon", ball, { ref = "BLN_Body", scale = size / 2.4 })
		if ok and mesh then
			ball.Transparency = 1
			knot.Transparency = 1
			for _, p in ipairs(PropMesh.parts(mesh)) do
				p.Material = Enum.Material.Foil
				p.Reflectance = if p.Name == "BLN_Ribbon" then 0 else 0.25
				p.CastShadow = false
			end
		end
	end

	local aBall = Instance.new("Attachment")
	aBall.Name = "PRK_StringTop"
	aBall.Position = Vector3.new(0, -size / 2, 0)
	aBall.Parent = ball
	local aHand = Instance.new("Attachment")
	aHand.Name = "PRK_StringHand"
	aHand.Parent = hand
	local rope = Instance.new("RopeConstraint")
	rope.Name = "PRK_String"
	rope.Attachment0 = aHand
	rope.Attachment1 = aBall
	rope.Length = length
	rope.Visible = true
	rope.Color = BrickColor.new("Institutional white")
	rope.Thickness = 0.04
	rope.Parent = ball

	local mass = ball:GetMass()
	local lift = Instance.new("VectorForce")
	lift.Name = "PRK_Lift"
	lift.Attachment0 = aBall
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.ApplyAtCenterOfMass = true
	lift.Force = Vector3.new(0, mass * workspace.Gravity * num(B.LIFT, 1.25), 0)
	lift.Parent = ball
	-- a little drag, so it bobs rather than swings. Less than the net lift
	-- (LIFT - 1 of its weight), or it would hover wherever it was made
	-- instead of rising until the string is taut.
	local drag = Instance.new("LinearVelocity")
	drag.Name = "PRK_Drag"
	drag.Attachment0 = aBall
	drag.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	drag.VectorVelocity = Vector3.zero
	drag.MaxForce = mass * workspace.Gravity * math.max(num(B.LIFT, 1.25) - 1, 0.05) * 0.5
	drag.RelativeTo = Enum.ActuatorRelativeTo.World
	drag.Parent = ball

	local bb = Instance.new("BillboardGui")
	bb.Name = "PRK_Words"
	bb.Adornee = ball
	bb.Size = UDim2.fromOffset(220, 46)
	bb.StudsOffsetWorldSpace = Vector3.new(0, size * 0.75, 0)
	bb.MaxDistance = 70
	bb.LightInfluence = 0
	bb.Parent = ball
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	-- wrapped first, then scaled: the pair is coupled (HANDOFF §2)
	t.TextWrapped = false
	t.TextScaled = false
	t.TextSize = 20
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeColor3 = Color3.fromRGB(10, 18, 34)
	t.TextStrokeTransparency = 0.2
	t.Size = UDim2.fromScale(1, 1)
	t.Text = tostring(B.TEXT or "SORRY FOR YOUR LOSS")
	t.Parent = bb

	model.PrimaryPart = ball
	model.Parent = folder
	-- The SERVER simulates it, so every client sees the same balloon and it
	-- does not depend on the wearer's client stepping physics (measured
	-- 2026-09-30: owned by the player, it hung frozen where it was made).
	-- The rope still pulls on it from the replicated hand.
	pcall(function() ball:SetNetworkOwner(nil) end)
	return model
end

function Pranks:balloon(target: Player?): Player?
	local plr = target
	if not plr then
		-- the worst day on the floor, if anybody is down; otherwise anybody
		local results = self:_results()
		local worst, worstNet = nil, 0
		for _, p in ipairs(self:_candidates()) do
			local net = results[p.Name] or 0
			if net < worstNet and not self:hasBalloon(p.Name) then worst, worstNet = p, net end
		end
		plr = worst or self:_victim()
	end
	if not plr or self:hasBalloon(plr.Name) then return nil end
	local m = self:_buildBalloon(plr)
	if not m then return nil end
	self.balloons[plr.Name] = m
	self:_banner("BALLOON", "A DELIVERY",
		("%s HAS BEEN SENT A BALLOON"):format(Names.upperForUser(plr.Name)),
		"It says " .. tostring((PR.BALLOON or {}).TEXT or "SORRY FOR YOUR LOSS") .. ". Nobody has died.", plr.Name)
	self:_log("BALLOON", plr.Name)
	return plr
end

-- THE DEBRIEF CHAIN and THE BIG HEAD, decided at the bell.
function Pranks:_decideMorning()
	local results = self:_results()
	local worst, worstNet, best, bestNet = nil, 0, nil, 0
	for name, net in pairs(results) do
		if Players:FindFirstChild(name) then
			if net < worstNet then worst, worstNet = name, net end
			if net > bestNet then best, bestNet = name, net end
		end
	end
	-- the chain needs a room: alone, you are both the best and the worst
	self.chainFor = if #Players:GetPlayers() >= 2 then worst else nil
	self.bigHeadFor = best
	-- OCT6 F1: the debrief was EVERY morning anybody won or lost (alone: the
	-- big head every profitable day). Now each is a chance per morning.
	if self.chainFor and self.rng:NextNumber() >= num(PR.MORNING_CHANCE, 1) then self.chainFor = nil end
	if self.bigHeadFor and self.rng:NextNumber() >= num(PR.BIG_HEAD_CHANCE, 1) then self.bigHeadFor = nil end
end

function Pranks:chain(name: string?): boolean
	local who = name or self.chainFor
	local plr = who and Players:FindFirstChild(who) :: Player?
	if not plr then return false end
	if not self:wear(plr, "POOP_CHAIN", "CHAIN") then return false end
	self:_banner("CHAIN", "THE DEBRIEF",
		("%s IS WEARING THE CHAIN TODAY"):format(Names.upperForUser(plr.Name)), "Yesterday was noted.", plr.Name)
	self:_log("CHAIN", plr.Name)
	return true
end

function Pranks:bigHead(name: string?): boolean
	local who = name or self.bigHeadFor
	local plr = who and Players:FindFirstChild(who) :: Player?
	if not plr then return false end
	if not self:wear(plr, "BIG_HEAD", "BIG_HEAD") then return false end
	self:_banner("BIG_HEAD", "THE DEBRIEF",
		("%s'S HEAD HAS GOT BIGGER"):format(Names.upperForUser(plr.Name)),
		"Yesterday went well. Everybody has noticed.", plr.Name)
	self:_log("BIG_HEAD", plr.Name)
	return true
end

-- LIQUIDATION FACE. Yields (the costume goes on).
function Pranks:face(plr: Player): boolean
	if self.faces[plr.Name] then return true end
	local kind = if self.rng:NextNumber() < num(PR.MEME_HEAD_CHANCE, 0.25) then "MEME_HEAD" else "UGLY_FACE"
	self.faces[plr.Name] = true
	if not self:wear(plr, kind, "FACE") then
		self.faces[plr.Name] = nil
		return false
	end
	self:_toast(plr, "YOU LOOK HOW THAT FELT.")
	self:_log("FACE", plr.Name, kind)
	return true
end

function Pranks:onTradeClosed(closed: any)
	if not self.trading or typeof(closed) ~= "table" then return end
	local pos = closed.position
	local who = pos and pos.openedBy
	local plr = typeof(who) == "string" and Players:FindFirstChild(who) :: Player? or nil
	if not plr then return end
	if closed.liquidated then
		task.spawn(function() self:face(plr :: Player) end)
	elseif (tonumber(closed.net) or 0) > 0 and self.faces[plr.Name] then
		-- a profitable close: the face has been earned back
		self.faces[plr.Name] = nil
		task.spawn(function() self:take((plr :: Player).Name, "FACE") end)
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- wiring
-- ═════════════════════════════════════════════════════════════════════
function Pranks:fire(id: string, target: Player?): any
	if id == "CASUAL_FRIDAY" then return self:casualFriday()
	elseif id == "TAIL" then return self:tail(target)
	elseif id == "CLOWN_SHOES" then return self:clownShoes(target)
	elseif id == "LAUNDRY_DAY" then return self:laundryDay(target)
	elseif id == "GOBLIN_BULL" then return self:goblinBull()
	elseif id == "DEMOTED" then return self:demoted(target)
	elseif id == "BALLOON" then return self:balloon(target)
	elseif id == "CHAIN" then return self:chain(target and target.Name)
	elseif id == "BIG_HEAD" then return self:bigHead(target and target.Name)
	elseif id == "FACE" then return target and self:face(target)
	elseif id == "LONG_NARROW" then return self:longNarrow(target)
	elseif id == "PYJAMAS" then return self:pyjamas(target)   -- OCT6 F6
	end
	return nil
end

function Pranks:onFortune(payload: any)
	if typeof(payload) ~= "table" or payload.phase ~= "land" then return end
	local id = ROWS[payload.id]
	if not id or not self.trading then return end
	self:fire(id)
end

function Pranks:onPhase(phase: string, payload: any)
	local was = self.trading
	self.trading = phase == PHASE.TRADING
	if self.trading ~= was then self.dayToken += 1 end

	if self.trading and not was then
		local token = self.dayToken
		local chainFor, bigFor = self.chainFor, self.bigHeadFor
		self.chainFor, self.bigHeadFor = nil, nil
		if chainFor or bigFor then
			local function morning()
				if self.dayToken ~= token then return end
				if chainFor then self:chain(chainFor) end
				if bigFor and self.dayToken == token then
					-- after the chain's banner has been read
					if chainFor then task.wait(num(PR.BANNER_HOLD, 4.5) + 0.5) end
					if self.dayToken == token then self:bigHead(bigFor) end
				end
			end
			-- OCT6 F1: not always the first thing of the day: a time in MORNING_WINDOW
			local mw = PR.MORNING_WINDOW
			local morningAt = if type(mw) == "table"
				then self.rng:NextNumber(num(mw[1], 4), math.max(num(mw[2], mw[1] or 4), num(mw[1], 4)))
				else num(PR.MORNING_DELAY, 4)
			task.delay(morningAt, function()
				if self.dayToken ~= token then return end
				--[[
					OCT4 P2: the morning debrief is a ritual, not a roll: it
					asks the EventDirector as a FREE start (no budget), so it
					waits out the quiet first seconds and any bad moment, and
					the day's first random event spaces after it.
				]]
				local ok, d = pcall(function()
					local m = script.Parent:FindFirstChild("EventDirector")
					return if m then (require(m) :: any).get() else nil
				end)
				if not ok or not d then morning() return end
				d:defer("MORNING_DEBRIEF", 0, { free = true }, function()
					return self.dayToken == token
				end, morning)
			end)
		end
	elseif was and not self.trading then
		-- the bell. Decide tomorrow first (Round's day trades are still there),
		-- then take everything off.
		local ending = phase == PHASE.LOBBY or phase == PHASE.COLLAPSE or phase == PHASE.CASHOUT
		if ending then
			self.chainFor, self.bigHeadFor = nil, nil
		else
			self:_decideMorning()
		end
		self.goblin = nil
		task.spawn(function() self:clearAll() end)
	end
	if phase == PHASE.PREP and typeof(payload) == "table" and payload.newRun then
		self.chainFor, self.bigHeadFor = nil, nil
	end
	if phase == PHASE.LOBBY or phase == PHASE.COLLAPSE or phase == PHASE.CASHOUT then
		self.chainFor, self.bigHeadFor = nil, nil
		if not was then task.spawn(function() self:clearAll() end) end
	end
end

-- Studio / dev panel. Studio-only for anything that dresses a real player
-- outside a test; returns a sentence either way.
function Pranks:devFire(id: string, username: string?): string
	if not table.find(IDS, id) then return "refused: NO SUCH PRANK " .. tostring(id) end
	local target = if username then Players:FindFirstChild(username) :: Player? else nil
	if username and not target then return "refused: NOBODY CALLED " .. tostring(username) end
	if (id == "FACE" or id == "CHAIN" or id == "BIG_HEAD") and not target then
		return "refused: " .. id .. " NEEDS A PLAYER"
	end
	local res = self:fire(id, target)
	if res == nil or res == false then return "refused: NOBODY TO PRANK" end
	local who = if typeof(res) == "Instance" then (res :: any).Name elseif target then target.Name else nil
	return "fired " .. id .. (if who then " on " .. who else "")
end

function Pranks:describe(): string
	local worn, people = 0, 0
	for _, st in pairs(self.stacks) do
		if #st.layers > 0 then
			people += 1
			worn += #st.layers
		end
	end
	local balloons = 0
	for _ in pairs(self.balloons) do balloons += 1 end
	return ("Pranks: %d costume(s) on %d player(s), %d balloon(s); tomorrow: chain %s, big head %s"):format(
		worn, people, balloons, tostring(self.chainFor or "nobody"), tostring(self.bigHeadFor or "nobody"))
end

return Pranks
