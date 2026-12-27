--!strict
--[[
	BrokeStreet — central tuning config.
	Single source of truth for every number. Server reads it to simulate,
	client reads it to render. Do not hardcode these values anywhere else.
]]

local Config = {}

-- ─────────────────────────────────────────────────────────────────────
-- SESSION / PARTY
-- ─────────────────────────────────────────────────────────────────────
Config.MAX_PLAYERS = 4

Config.PARTY_MODES = {
	Solo  = 1,
	Duo   = 2,
	Trio  = 3,
	Squad = 4,
}

-- ─────────────────────────────────────────────────────────────────────
-- ROUND STRUCTURE
-- A "run" is a sequence of DAYS. Each day: TRADING → SETTLEMENT → SHOP.
-- The bank is SHARED by the whole party. One player can sink everyone.
-- ─────────────────────────────────────────────────────────────────────
Config.PHASE = {
	LOBBY      = "LOBBY",
	PREP       = "PREP",        -- opening bell countdown; quota revealed
	TRADING    = "TRADING",
	SETTLEMENT = "SETTLEMENT",  -- positions force-closed, quota checked
	DEBRIEF    = "DEBRIEF",     -- who made what, who cost what
	SHOP       = "SHOP",
	COLLAPSE   = "COLLAPSE",    -- run over
}

Config.PHASE_DURATION = {
	PREP       = 12,  -- get to your desk; the day's quota goes up on the board
	TRADING    = 300, -- 5 minutes, per the design transcript
	SETTLEMENT = 10,  -- the reveal
	DEBRIEF    = 14,  -- the part where you find out whose fault it was
	SHOP       = 75,  -- spend before the next day
	COLLAPSE   = 20,
}

-- Sub-beats inside the trading phase. Volatility is already U-shaped in
-- MarketModel; these let the UI name what the market is doing so the day has
-- a felt rhythm instead of being one flat 5-minute block.
Config.TRADING_BEATS = {
	OPEN    = { fromEnd = 300, label = "OPENING BELL" },
	MID     = { fromEnd = 255, label = "MIDDAY" },
	CLOSING = { fromEnd = 60,  label = "CLOSING BELL" },
	FINAL   = { fromEnd = 15,  label = "FINAL SECONDS" },
}

-- warn the room when the quota is not going to make itself
Config.QUOTA_WARN_AT = 90

-- ─────────────────────────────────────────────────────────────────────
-- ECONOMY
-- Bank is shared and PERSISTS across days within a run.
-- Shop spending comes straight out of the same pool the quota measures,
-- so every purchase is a real gamble against the deadline.
-- ─────────────────────────────────────────────────────────────────────
Config.STARTING_BANK = 50_000

--[[
	Quota for a given day. Superlinear, so late days demand leverage and risk.

	ANCHORED TO THE STARTING BANK. The quota is checked against Bank BALANCE,
	which starts at STARTING_BANK and persists across days — so a day-one quota
	below the starting bank is passed by doing nothing at all. That was true
	until 2026-09-27: day one asked $28,000 of Intern and $40,000 of Broker
	against a $50,000 opening balance, and both were free.

	The growth term is what difficulty scales; the floor is not. So day one
	always demands real profit equal to the old day-one number, and the back
	half of the curve — which is already tuned — barely moves: Broker day 7
	goes from $817,000 to $867,000.
]]
function Config.getQuota(day: number, difficultyMult: number): number
	local growth = 40_000 * (day ^ 1.55) * difficultyMult
	return math.floor((Config.STARTING_BANK + growth) / 1000 + 0.5) * 1000
end

-- ─────────────────────────────────────────────────────────────────────
-- DIFFICULTY  (chosen in the lobby)
-- ─────────────────────────────────────────────────────────────────────
-- Difficulty is NOT just "bigger numbers". The interesting levers are the ones
-- that change how HONEST the chart is:
--
--   trendPersistence  how much the momentum crowd outweighs the value crowd.
--                     High and a move that starts tends to keep going, so the
--                     chart is readable. Low and every push gets faded, which
--                     is what a whipsaw actually IS.
--   burstsPerMin      rate of unexplained jumps — the "and sometimes things
--                     just happen" term. Andrew's ask: the randomness goes
--                     UP with difficulty, it is not just bigger numbers.
--   burstSize         typical size of one of those jumps.
--   correlation       how much every asset shares one move. High correlation
--                     means diversifying stops saving you — on WOLF the whole
--                     board dumps together.
Config.DIFFICULTIES = {
	{
		id = "Intern",       label = "INTERN",
		quotaMult = 0.70, volatilityMult = 0.85, heatMult = 0.70, eventChanceMult = 0.75,
		payoutMult = 1.00,
		trendPersistence = 1.30, burstsPerMin = 0.5, burstSize = 0.010, correlation = 0.45,
		blurb = "Trends hold. When something moves, there is a reason.",
	},
	{
		id = "Broker",       label = "BROKER",
		quotaMult = 1.00, volatilityMult = 1.00, heatMult = 1.00, eventChanceMult = 1.00,
		payoutMult = 1.25,
		trendPersistence = 1.00, burstsPerMin = 1.2, burstSize = 0.016, correlation = 0.60,
		blurb = "The intended experience. Trends hold until they do not.",
	},
	{
		id = "Shark",        label = "SHARK",
		quotaMult = 1.45, volatilityMult = 1.15, heatMult = 1.35, eventChanceMult = 1.35,
		payoutMult = 1.75,
		trendPersistence = 0.76, burstsPerMin = 2.4, burstSize = 0.024, correlation = 0.78,
		blurb = "Thinner book, faster reversals, and things that just happen.",
	},
	{
		id = "WolfOfWallSt", label = "WOLF",
		quotaMult = 2.00, volatilityMult = 1.30, heatMult = 1.75, eventChanceMult = 1.70,
		payoutMult = 2.50,
		trendPersistence = 0.52, burstsPerMin = 4.0, burstSize = 0.034, correlation = 0.92,
		blurb = "Whipsaws, air pockets, and the whole board moving as one.",
	},
}

-- ─────────────────────────────────────────────────────────────────────
-- ASSETS  (tickers + styling from reference/frames/05_TRADING_GUI_MASTER.png)
-- Base % moves stay SMALL on purpose. Leverage supplies the drama.
-- ─────────────────────────────────────────────────────────────────────
Config.ASSETS = {
	{
		id = "BTC",  name = "Bitcoin",     color = Color3.fromRGB(245, 179, 1),
		startPrice = 1015.48, volatility = 0.0042, drift = 0.00004,
		tickSize = 0.01,
		newsSensitivity = 1.35,
		beta = 1.40,
		blurb = "Maximum volatility. The degenerate's choice.",
	},
	{
		id = "GOLD", name = "Gold",        color = Color3.fromRGB(212, 175, 55),
		startPrice = 1501.23, volatility = 0.0011, drift = 0.00001,
		tickSize = 0.01,
		newsSensitivity = 0.70,
		beta = -0.85,
		blurb = "Slow and safe. Spikes when the world is on fire.",
	},
	{
		id = "OIL",  name = "Crude Oil",   color = Color3.fromRGB(70, 70, 76),
		startPrice = 1495.04, volatility = 0.0024, drift = 0.00000,
		tickSize = 0.01,
		newsSensitivity = 1.60,
		beta = 0.60,
		blurb = "Lives and dies by the headlines.",
	},
	{
		id = "BNN",  name = "Bananacorp",  color = Color3.fromRGB(231, 76, 60),
		startPrice = 100.91,  volatility = 0.0068, drift = -0.00002,
		tickSize = 0.01,
		newsSensitivity = 1.90,
		beta = 1.75,
		blurb = "A meme stock. Pumps and dumps on a whim.",
	},
	{
		id = "STONK", name = "Stonk Ind.", color = Color3.fromRGB(46, 204, 64),
		startPrice = 1504.51, volatility = 0.0031, drift = 0.00002,
		tickSize = 0.01,
		newsSensitivity = 1.15,
		beta = 1.00,
		blurb = "A perfectly normal company. Allegedly.",
	},
	{
		id = "AERO", name = "Aerotyne Intl.", color = Color3.fromRGB(190, 120, 220),
		startPrice = 6.12, volatility = 0.0095, drift = -0.00006,
		tickSize = 0.001,
		newsSensitivity = 2.10,
		beta = 1.90,
		blurb = "A cutting-edge tech firm out of a garage in Dubuque.",
	},
	{
		id = "DOGZ", name = "Dogz Coin", color = Color3.fromRGB(255, 140, 60),
		startPrice = 0.4207, volatility = 0.0110, drift = -0.00010,
		tickSize = 0.0001,
		newsSensitivity = 2.35,
		beta = 2.10,
		blurb = "It was a joke. It is still a joke. It is worth money.",
	},
	{
		id = "MOON", name = "Moonshot Mining", color = Color3.fromRGB(120, 200, 255),
		startPrice = 14.38, volatility = 0.0074, drift = 0.00003,
		tickSize = 0.001,
		newsSensitivity = 1.70,
		beta = 1.55,
		blurb = "They have not found anything yet. That is the opportunity.",
	},
	{
		id = "VOLT", name = "Voltaic Motors", color = Color3.fromRGB(80, 220, 200),
		startPrice = 241.60, volatility = 0.0048, drift = 0.00004,
		tickSize = 0.01,
		newsSensitivity = 1.45,
		beta = 1.25,
		blurb = "Deliveries next quarter. Every quarter.",
	},
	{
		id = "BRIK", name = "Brickhouse Rlty", color = Color3.fromRGB(176, 140, 110),
		startPrice = 783.90, volatility = 0.0014, drift = 0.00002,
		tickSize = 0.01,
		newsSensitivity = 0.55,
		beta = 0.35,
		blurb = "Boring. Profitable. Nobody at this firm owns any.",
	},
}

-- ─────────────────────────────────────────────────────────────────────
-- MARKET SIMULATION
-- ─────────────────────────────────────────────────────────────────────
-- NOT the market's dial (corrected 2026-10-04, L2). MarketModel never reads
-- this; the live dial is Config.MARKET.VOL_GAIN (see the DEAD note after it).
-- Its only reader is the terminal's candle-range estimate
-- (client/UI/Terminal.luau), which was calibrated with it as a factor, so
-- the value stays. The per-asset volatilities below are shape only.
Config.VOLATILITY_SCALE     = 0.070

-- How fast a news/event impulse bleeds away. MarketModel adds `shock` to an
-- asset's drift on every sim step and then multiplies it by this, so one
-- impulse keeps paying out for about 1/(1 - decay) steps.
--
-- This number therefore has to be shared by THREE places — the model that
-- decays it, and News and Events, which must pre-divide by the accumulation so
-- that "a 3% headline" means a 3% move. It lived in all three separately and
-- would have drifted the first time anyone retuned it: at 0.975 an undivided
-- 3% headline arrives as a ~200% move and a -7.5% flash crash as -95%.
Config.MARKET_SHOCK_DECAY   = 0.975

-- Total multiplier a single impulse earns as it decays. Derived, never typed.
Config.SHOCK_ACCUMULATION   = 1 / (1 - Config.MARKET_SHOCK_DECAY)

-- How much of a news or event move STICKS.
--
-- Without this, nothing sticks at all. The shock channel decays to nothing and
-- MEAN_REVERT drags the price right back to where it started, so a headline
-- was a ~20-second blip that had completely vanished inside a minute — the
-- pipeline blew up and by the end of the day oil was exactly where it opened.
-- Measured before the fix: a requested +3.00% peaked at +1.69% and was +0.00%
-- after 60 seconds.
--
-- So a shock now also moves the asset's ANCHOR, which is the level the spring
-- pulls toward. At 0 the old behaviour returns (pure spike, fully erased). At
-- 1 the whole move is permanent repricing and nothing pulls back. In between,
-- the price spikes past its new level and settles onto it, which is what a
-- real market does with news.
Config.SHOCK_PERMANENCE     = 0.60

Config.MARKET_TICK_RATE     = 6     -- server price steps per second
Config.MARKET_BROADCAST_HZ  = 6     -- replication rate (client interpolates)
-- Half the day on screen at once. At 24 candles of 3s you saw 72s of a 300s
-- day — a quarter of the session — so any move that took a minute to develop
-- filled the whole window and read as a straight line. 30 candles of 5s shows
-- 150s, enough for a push, a top and a reversal to appear together, while
-- keeping candles fat enough to read one at a time.
-- (Then 30 of 5s.)
-- The whole day on screen (playtest 2026-09-27, against RSE2). RSE2 shows ~130
-- candles of a session; zoomed out that far the candle-to-candle jitter
-- averages away and the waves are what you see. 100 candles of 3s is exactly
-- one 300s day, so the chart is "today so far" plus the tail of yesterday.
Config.CANDLE_SECONDS        = 3
Config.CHART_VISIBLE_CANDLES = 100

-- ─────────────────────────────────────────────────────────────────────
-- MARKET SIMULATION — why this looks the way it does
--
-- The previous build picked one of fourteen chart FORMATIONS per day and
-- pulled price along it. That was backwards. Shapes in a real market are not
-- drawn, they are the RESIDUE of people trading against each other, and a
-- library of shapes is memorisable: learn fourteen curves and the game is
-- solved. Two of them were literally straight lines, which is exactly what
-- playtesting saw.
--
-- So nothing here describes a shape. These are FORCES, and the shapes fall out
-- of them. There are four sources of movement, deliberately distinct:
--
--   1. BANDS        three mean-reverting components at different half-lives,
--                   summed. This is the one that matters most. Real charts are
--                   roughly self-similar — a 1-minute chart and an hour chart
--                   look like each other — and summing processes across
--                   timescales is what produces that. One band alone gives a
--                   wandering line; three gives structure inside structure.
--
--   2. PARTICIPANTS momentum traders chase strength, value traders fade
--                   extension. The fight between them is what makes a trend
--                   persist and then snap. Crucially the TURN is emergent: it
--                   happens when the value side finally outweighs the momentum
--                   side, which depends on how far and how fast price ran —
--                   not on a keyframe at t=0.62.
--
--   3. LIQUIDITY    the book thins when things move fast, so the same order
--                   pushes price further. This is what makes fast moves
--                   accelerate, and it is where gaps and stop-cascades come
--                   from without any of them being scripted.
--
--   4. BURSTS       and sometimes things just happen. Rate and size scale with
--                   difficulty (see DIFFICULTIES above).
--
-- News is a fifth input and stays separate: it moves an asset's FAIR VALUE,
-- and the value traders then drag price toward it. So a headline is
-- intermediated by the market rather than injected into the price, which is
-- both more realistic and the reason a headline leaves a permanent mark.
-- ─────────────────────────────────────────────────────────────────────
Config.MARKET = {
	-- Three timescales. halfLife in seconds, sigma is per-second volatility
	-- before the asset's own multiplier. Slow band carries the session's
	-- direction; fast band is the chop you trade around.
	BANDS = {
		{ halfLife = 300, sigma = 0.0030 },
		{ halfLife = 34,  sigma = 0.0008 },
		{ halfLife = 7,   sigma = 0.0003 },
	},

	-- Momentum: trend-followers buying strength. Gain is scaled by the
	-- difficulty's trendPersistence. MEMORY is how many seconds of return they
	-- react to — short and they chase noise, long and they never turn up.
	-- Keep this LOW. Momentum is positive feedback: at 0.46 the loop gain
	-- was above one and every chart became a ±10% pendulum with a 40-second
	-- period (measured 2026-09-27, lag-8 autocorrelation +0.5). Trend phases
	-- now carry the direction, so this only has to add follow-through.
	MOMENTUM_GAIN = 0.08,
	MOMENTUM_MEMORY = 9,

	-- Value: traders fading a move that has gone too far from fair value.
	-- DEADBAND is how far price must stray before they care at all; without it
	-- they smother every small move and the chart goes flat.
	VALUE_GAIN = 0.20,
	VALUE_DEADBAND = 0.009,

	-- Liquidity thins as recent volatility rises, so impact per unit of flow
	-- grows exactly when the market is already moving.
	LIQUIDITY_FLOOR = 0.34,
	LIQUIDITY_FADE = 0.5,
	IMPACT = 0.0058,

	-- Stop cascades. Move more than TRIGGER within WINDOW seconds and resting
	-- stops fire, adding flow in the SAME direction — the thing that turns an
	-- ordinary drop into an air pocket. COOLDOWN stops it self-feeding forever.
	STOP_TRIGGER = 0.0135,
	STOP_WINDOW = 6,
	STOP_FLOW = 0.58,
	STOP_COOLDOWN = 18,

	-- Self-exciting volatility: a big move raises the chance of the next one,
	-- decaying back down. This is what produces busy stretches and quiet
	-- stretches instead of uniform jitter.
	EXCITE_DECAY = 0.945,
	EXCITE_GAIN = 2.4,
	EXCITE_MAX = 3.4,

	-- Price remembers where it turned. Approaching an old high or low adds
	-- resistance; breaking through releases flow the other side of it. This is
	-- the structure that makes the chart worth reading for TIMING, which is the
	-- half of the skill the news feed cannot give you.
	LEVEL_MEMORY = 8,
	LEVEL_TOLERANCE = 0.004,
	-- Keep both SMALL. At 0.34 / 0.48 levels pinned price flat and then broke
	-- into one giant candle: measured, they alone took the biggest candle in a
	-- 150s window from ~6x the median to ~20x (playtest 2026-09-27: "flat,
	-- flat, then it spikes"). Levels should nudge, not script.
	LEVEL_DEFEND = 0.10,
	LEVEL_BREAK = 0.05,

	-- How fast price closes the gap to fair value after news reprices it.
	FAIR_VALUE_PULL = 0.02,

	-- Per-second random walk of fair value itself. Without it every force
	-- above is a spring back to the open and a day cannot go anywhere.
	FAIR_WANDER = 0.0010,

	-- TREND PHASES. A market-wide phase (EXPANSION / SELL-OFF / CHOP) plus a
	-- private trend per asset, each lasting PHASE_MIN..PHASE_MAX seconds, both
	-- nudging fair value. This is where RSE2's long waves come from; the forces
	-- above make the texture, the phases make the shape. The market phase is
	-- named on the terminal, the per-asset ones are not — reading those is the
	-- game. Lengths scale by trendPersistence^0.5 (Wolf phases are shorter)
	-- and drift by trendPersistence (Intern trends are clearer).
	PHASE_MIN = 45,
	PHASE_MAX = 110,
	TREND_DRIFT = 0.0012, -- log-return per second at full strength, before asset scale
	PHASE_BLEND = 8,       -- seconds to ease from one phase's drift into the next
}

-- ─────────────────────────────────────────────────────────────────────
-- CHART PATTERNS — the structural layer
--
-- The statistical model underneath (GARCH clustering, regimes, correlation,
-- fat tails) produces convincing TEXTURE but no SHAPE. Every one of its layers
-- works per-tick, so a regime change only makes the wiggles bigger — it never
-- makes the price GO anywhere. The result is a chart you cannot have an
-- opinion about: busy, but unreadable.
--
-- So each asset now runs a PATTERN across the day: a real trader formation,
-- expressed as a normalised path. Price is pulled toward that path instead of
-- toward a static anchor, and all the noise rides on top. Shapes emerge, and
-- "that's a bull flag" becomes a thing a player can say and act on.
--
-- `keys` is { progress 0..1, level } where level is a multiple of the
-- pattern's amplitude. 0 is the day's open. Levels are deliberately not
-- symmetric — real formations are lopsided.
--
-- `tier` gates which difficulties can roll it (see DIFFICULTIES below):
--   clean     legible, and the obvious read is the correct one
--   reversal  looks like a continuation until it very much is not
--   trap      designed to punish confidence
-- ─────────────────────────────────────────────────────────────────────
Config.PATTERNS = {
	{
		id = "BART", label = "Bart", tier = "clean", weight = 9, amplitude = 0.055,
		blurb = "Flat, vertical spike, flat, vertical drop. The meme is real.",
		keys = { {0,0}, {0.28,0.02}, {0.35,1.00}, {0.62,0.97}, {0.69,0.04}, {1,0.00} },
	},
	{
		id = "INVERSE_BART", label = "Inverse Bart", tier = "clean", weight = 7, amplitude = 0.055,
		blurb = "Bart upside down. Flush, plateau, snap back.",
		keys = { {0,0}, {0.28,-0.02}, {0.35,-1.00}, {0.62,-0.97}, {0.69,-0.04}, {1,0.00} },
	},
	{
		id = "STAIRS", label = "Stair-step", tier = "clean", weight = 8, amplitude = 0.070,
		blurb = "Rally, rest, rally, rest. Trend-followers' favourite.",
		keys = { {0,0}, {0.15,0.30}, {0.25,0.28}, {0.40,0.60}, {0.50,0.58}, {0.65,0.85}, {0.75,0.83}, {1,1.00} },
	},
	{
		id = "STAIRS_DOWN", label = "Falling stairs", tier = "clean", weight = 6, amplitude = 0.070,
		blurb = "The same, downhill. Every bounce is a chance to be wrong.",
		keys = { {0,0}, {0.15,-0.30}, {0.25,-0.28}, {0.40,-0.60}, {0.50,-0.58}, {0.65,-0.85}, {0.75,-0.83}, {1,-1.00} },
	},
	{
		id = "BULL_FLAG", label = "Bull flag", tier = "clean", weight = 8, amplitude = 0.065,
		blurb = "Sharp run, tight drift back, then continuation.",
		keys = { {0,0}, {0.25,0.75}, {0.45,0.56}, {0.60,0.62}, {1,1.00} },
	},
	{
		id = "BEAR_FLAG", label = "Bear flag", tier = "clean", weight = 7, amplitude = 0.065,
		blurb = "Sharp drop, a hopeful bounce, then more drop.",
		keys = { {0,0}, {0.25,-0.75}, {0.45,-0.56}, {0.60,-0.62}, {1,-1.00} },
	},
	{
		id = "GRIND_UP", label = "Grind", tier = "clean", weight = 5, amplitude = 0.045,
		blurb = "Boring, relentless, up. Barely a pullback to enter on.",
		keys = { {0,0}, {0.25,0.25}, {0.50,0.50}, {0.75,0.75}, {1,1.00} },
	},
	{
		id = "GRIND_DOWN", label = "Bleed", tier = "clean", weight = 5, amplitude = 0.045,
		blurb = "Boring, relentless, down. Death by a thousand ticks.",
		keys = { {0,0}, {0.25,-0.25}, {0.50,-0.50}, {0.75,-0.75}, {1,-1.00} },
	},
	{
		id = "CUP_HANDLE", label = "Cup and handle", tier = "clean", weight = 5, amplitude = 0.060,
		blurb = "Rounded bottom, one last dip, then out the top.",
		keys = { {0,0}, {0.12,-0.15}, {0.30,-0.55}, {0.50,-0.50}, {0.65,-0.10}, {0.75,-0.25}, {1,0.65} },
	},
	{
		id = "DOUBLE_TOP", label = "Double top", tier = "reversal", weight = 7, amplitude = 0.065,
		blurb = "Twice to the same ceiling. The second one is a lie.",
		keys = { {0,0}, {0.22,0.90}, {0.38,0.50}, {0.58,0.92}, {0.72,0.45}, {1,-0.50} },
	},
	{
		id = "HEAD_SHOULDERS", label = "Head and shoulders", tier = "reversal", weight = 6, amplitude = 0.070,
		blurb = "Three peaks, the middle one highest, then the neckline goes.",
		keys = { {0,0}, {0.15,0.60}, {0.25,0.35}, {0.45,1.00}, {0.58,0.33}, {0.72,0.62}, {0.85,0.25}, {1,-0.40} },
	},
	{
		id = "CAPITULATION", label = "Capitulation", tier = "reversal", weight = 6, amplitude = 0.085,
		blurb = "A slow bleed, then everyone panics at once, then it recovers.",
		keys = { {0,0}, {0.30,-0.40}, {0.55,-0.70}, {0.65,-1.00}, {0.72,-0.55}, {1,-0.20} },
	},
	{
		id = "BLOWOFF", label = "Blow-off top", tier = "trap", weight = 6, amplitude = 0.090,
		blurb = "Accelerating, parabolic, euphoric — then nothing underneath it.",
		keys = { {0,0}, {0.30,0.25}, {0.50,0.50}, {0.68,0.85}, {0.78,1.00}, {0.84,0.72}, {1,-0.30} },
	},
	{
		id = "CHOP", label = "Chop", tier = "trap", weight = 7, amplitude = 0.050,
		blurb = "Range-bound. Goes nowhere and takes your margin doing it.",
		keys = { {0,0}, {0.12,0.55}, {0.24,-0.50}, {0.38,0.50}, {0.52,-0.55}, {0.66,0.45}, {0.80,-0.50}, {1,0.05} },
	},
}

-- A fakeout runs the pattern normally, then INVERTS the remainder partway
-- through. It is the single most important difficulty lever: it punishes
-- reading the chart confidently, which is exactly what separates a Wolf run
-- from an Intern run. Where in the pattern the betrayal happens:
Config.FAKEOUT_WINDOW = { 0.45, 0.75 }

-- How hard price is pulled onto the pattern path, before difficulty scaling.
-- This replaces the old static-anchor spring. Too high and the chart is a
-- drawn line with no life; too low and the shape never reads.
Config.PATTERN_PULL = 0.055

-- ─────────────────────────────────────────────────────────────────────
-- TRADING
-- ─────────────────────────────────────────────────────────────────────
Config.LEVERAGE_LADDER = { 1, 5, 10, 25, 50, 100 }

Config.STAKE_STEPS = { 1_000, 5_000, 10_000, 50_000, 100_000, 500_000, 1_000_000 }

-- Liquidation wipes only the position's margin, never the whole bank.
-- Loud and frequent, but survivable.
Config.LIQUIDATION_THRESHOLD = 0.90  -- lose 90% of margin → auto-close
Config.FEE_RATE              = 0.0008
Config.MAX_OPEN_POSITIONS    = 4

-- ── RISK (playtest 2026-09-27: "the player basically never loses money") ──
-- Losses were capped at the stake while gains were uncapped, so 100x on the
-- whole Bank was a free option: 50k became 281k in two seconds on one BTC
-- pop. Three real-broker rules close it without banning big leverage.
--
-- 1. POSITION LIMIT. Stake x leverage may not exceed this multiple of the
--    Bank at the moment you open. 100x is still there — on a small stake.
Config.MAX_NOTIONAL_MULT = 10
-- 2. SPREAD + SLIPPAGE. You buy above the price and sell below it, and a big
--    order moves the price against you. Both are paid on the way in AND out,
--    and the open position is marked at the price you could actually sell
--    at, so a 100x scalp starts visibly underwater. SPREAD scales with the
--    asset's volatility (sqrt, vs a 0.4% reference); SLIPPAGE is per $1M of
--    notional.
Config.SPREAD_BASE       = 0.0003
Config.SLIPPAGE_PER_M    = 0.0020
-- 3. LIQUIDATION IS A REAL LOSS. A liquidated position loses its whole stake,
--    and in a fast market the fill can be worse than that: the overshoot
--    (up to this multiple of the stake) comes out of the Bank.
Config.LIQUIDATION_OVERSHOOT_MAX = 1.5

-- ─────────────────────────────────────────────────────────────────────
-- HEAT  (the arrest layer)
-- Sources are modelled on what actually sank Jordan Belfort:
-- pump-and-dump manipulation, insider tips, laundering, bribery.
-- Clean trading generates ZERO heat. Heat is always a choice.
-- ─────────────────────────────────────────────────────────────────────
Config.HEAT_MAX = 100

Config.HEAT_SOURCES = {
	INSIDER_TIP      = 14,  -- peek at the next headline before it fires
	PUMP_AND_DUMP    = 22,  -- artificially spike an asset you already hold
	SPOOF_ORDERS     = 10,  -- fake order book pressure
	BRIBE_REGULATOR  = 18,  -- works, but it is itself a crime
	OFFSHORE_MOVE    = 12,  -- hide cash from the quota audit
	SUSPICIOUS_WIN   = 8,   -- applied when a trade wins big right after a tip
	SEC_AUDIT        = 18,  -- fortune event: an SEC agent in the lobby
	NOISE_COMPLAINT  = 8,   -- fortune event: the police, about the party
}

Config.HEAT_DECAY_PER_DAY = 10  -- lie low and it cools off

-- Heat is a PARTY-WIDE meter: the firm is investigated, not the individual.
-- But the arrest lands on whoever generated the most heat. Blame is personal.
Config.HEAT_SHARED = true

Config.ARREST_THRESHOLD   = 100
Config.JAIL_DURATION      = 45     -- seconds benched; teammates keep trading
Config.JAIL_CASH_PENALTY  = 0.15   -- 15% of bank seized

-- The fraction of Bank the Offshore Account keeps out of a seizure.
-- This number is QUOTED to the player in the SHOP_ITEMS description below, so
-- it has to live in exactly one place or the two drift apart and the item lies.
Config.OFFSHORE_SHELTER   = 0.25

-- Bail (DESIGN.md Q-C). Priced to be a real argument at 50k of starting Bank —
-- "is he worth twenty thousand dollars?" — and to keep hurting as the quota
-- grows, so springing someone on day 6 is a genuine sacrifice.
Config.BAIL_BASE          = 20_000
Config.BAIL_DAY_SCALE     = 0.35

-- The arrest sequence. Deadpan, present tense, one beat each
-- (docs/DESIGN_SYSTEM.md §8). "%s" is the target's name and is substituted
-- only where it appears. `at` is seconds from the elevator ding.
-- The room's staging (doors, officer, cell) rides these same beats — see
-- src/server/Services/ArrestStaging.luau.
Config.ARREST_BEATS = {
	{ step = "ding",  at = 0.00, text = "The elevator dings. Nobody called the elevator." },
	{ step = "doors", at = 1.30, text = "The doors open. Two people in bad suits step out." },
	{ step = "walk",  at = 2.50, text = "They are walking to %s's desk." },
	{ step = "cuff",  at = 5.00, text = "%s is in cuffs." },
	{ step = "jail",  at = 6.20, text = "%s has been taken into custody." },
}

-- ─────────────────────────────────────────────────────────────────────
-- PERSISTENT CASH  (personal, survives the run — DESIGN.md §3)
-- Never Bank. Never purchasable with Robux. Buys cosmetics only.
-- These two are the whole payout curve, so they belong next to each other.
-- ─────────────────────────────────────────────────────────────────────
Config.CASH_PER_DAY       = 2_500  -- per day survived, before difficulty payoutMult
Config.CASH_OVERFLOW_RATE = 0.04   -- fraction of quota overflow paid out as Cash

-- ─────────────────────────────────────────────────────────────────────
-- RANDOM EVENTS  ("the market doesn't always play fair")
-- ─────────────────────────────────────────────────────────────────────
Config.EVENT_CHANCE_PER_DAY   = 0.65
Config.EVENT_MIN_SPACING      = 45  -- seconds between events in one day

-- ─────────────────────────────────────────────────────────────────────
-- SIGNAL vs NOISE
-- Some feed posts MUST be meaningless. If every post is a signal the feed
-- is just a button that prints money, and reading it stops being a skill.
-- ─────────────────────────────────────────────────────────────────────
Config.NEWS_SIGNAL_RATIO   = 0.45  -- 45% of posts actually move the market
Config.NEWS_LEAD_TIME      = 4.0   -- seconds between headline and price reaction

Config.NEWS_INTERVAL = { MIN = 9, MAX = 20 }  -- seconds between posts in TRADING

-- Feed sources. `weight` is how often each speaks; `credibility` is shown in the
-- UI and is a deliberate lie for Trading Memes — noise that looks trustworthy is
-- the whole point of the signal/noise game.
Config.NEWS_SOURCES = {
	{ id = "TRAMP",  handle = "@DonnyJTramp",  display = "Donny J. Tramp",
	  weight = 3, tint = Color3.fromRGB(88, 160, 232), verified = true },
	{ id = "MEMES",  handle = "@TradingMemes", display = "Trading Memes",
	  weight = 3, tint = Color3.fromRGB(231, 76, 60), verified = false },
	{ id = "LCT",    handle = "@LCT_Newsroom", display = "LCT",
	  weight = 4, tint = Color3.fromRGB(245, 179, 1), verified = true },
}

-- SIGNAL — these move the market. `impact` is a fraction applied to the named
-- asset(s) after NEWS_LEAD_TIME, scaled by that asset's newsSensitivity.
-- Keep magnitudes modest: leverage supplies the drama (see MARKET.VOL_GAIN).
Config.NEWS_SIGNAL = {
	{ src = "LCT",   text = "BREAKING: CENTRAL BANK SIGNALS EMERGENCY RATE CUT",      effects = { BTC = 0.030, STONK = 0.022, GOLD = -0.012 } },
	{ src = "LCT",   text = "BREAKING: PIPELINE SHUTDOWN CONFIRMED OVERNIGHT",        effects = { OIL = 0.048, GOLD = 0.014 } },
	{ src = "LCT",   text = "BREAKING: REGULATORS OPEN PROBE INTO CRYPTO EXCHANGES",  effects = { BTC = -0.042, GOLD = 0.016 } },
	{ src = "LCT",   text = "BREAKING: STONK IND. POSTS RECORD QUARTER",              effects = { STONK = 0.038 } },
	{ src = "LCT",   text = "BREAKING: STONK IND. AUDITOR RESIGNS WITHOUT COMMENT",   effects = { STONK = -0.045 } },
	{ src = "LCT",   text = "BREAKING: BANANACORP RECALLS ENTIRE PRODUCT LINE",       effects = { BNN = -0.062 } },
	{ src = "LCT",   text = "BREAKING: BANANACORP ANNOUNCES SURPRISE BUYBACK",        effects = { BNN = 0.058 } },
	{ src = "LCT",   text = "BREAKING: GOLD RESERVES REVISED SHARPLY DOWNWARD",       effects = { GOLD = 0.034 } },
	{ src = "LCT",   text = "BREAKING: MAJOR FUND LIQUIDATES ENTIRE OIL BOOK",        effects = { OIL = -0.040 } },
	{ src = "TRAMP", text = "The banks are FINISHED. Everyone knows it. Sad!",         effects = { STONK = -0.030, GOLD = 0.020 } },
	{ src = "TRAMP", text = "Just bought a LOT of bananas. Tremendous company.",       effects = { BNN = 0.050 } },
	{ src = "TRAMP", text = "Digital money is a scam run by very stupid people.",      effects = { BTC = -0.036 } },
	{ src = "TRAMP", text = "Gold is the only REAL money. Always has been.",           effects = { GOLD = 0.026 } },
	{ src = "TRAMP", text = "Oil prices are going to come DOWN. Believe me.",          effects = { OIL = -0.028 } },
	{ src = "TRAMP", text = "I'm feeling very bullish today. Very, very bullish.",     effects = { BTC = 0.024, STONK = 0.018 } },
	{ src = "TRAMP", text = "I'm feeling bearish today. Don't ask me why.",            effects = { BTC = -0.022, STONK = -0.016 } },
	{ src = "MEMES", text = "leaked: bananacorp ceo seen buying his own stock",        effects = { BNN = 0.044 } },
	{ src = "MEMES", text = "my uncle at the exchange says sell oil. he is never wrong", effects = { OIL = -0.032 } },
	{ src = "LCT",   text = "BREAKING: AEROTYNE PATENT FILING CONFIRMED GENUINE",      effects = { AERO = 0.075 } },
	{ src = "LCT",   text = "BREAKING: AEROTYNE OPERATES FROM A RESIDENTIAL GARAGE",   effects = { AERO = -0.082 } },
	{ src = "LCT",   text = "BREAKING: VOLTAIC MOTORS DELAYS DELIVERIES AGAIN",        effects = { VOLT = -0.046, MOON = -0.014 } },
	{ src = "LCT",   text = "BREAKING: MOONSHOT MINING ANNOUNCES A FIND",              effects = { MOON = 0.068, GOLD = 0.012 } },
	{ src = "LCT",   text = "BREAKING: BRICKHOUSE REALTY RAISES ITS DIVIDEND",         effects = { BRIK = 0.022 } },
	{ src = "TRAMP", text = "Dogz Coin is the future of money. I own none of it.",      effects = { DOGZ = 0.070 } },
	{ src = "TRAMP", text = "Voltaic makes a beautiful car. Tremendous doors.",         effects = { VOLT = 0.034 } },
	{ src = "MEMES", text = "dogz coin dev wallet just moved. probably nothing",        effects = { DOGZ = -0.090 } },
	{ src = "MEMES", text = "aerotyne is the next big thing trust me bro",              effects = { AERO = 0.058 } },
}

-- NOISE — these move nothing, ever. Without them the feed is a button that
-- prints money and reading it stops being a skill (DESIGN.md §5).
Config.NEWS_NOISE = {
	{ src = "MEMES", text = "buy high sell low. this is financial advice" },
	{ src = "MEMES", text = "my portfolio is down 94% but my conviction is up" },
	{ src = "MEMES", text = "the chart looks like a hat. bullish" },
	{ src = "MEMES", text = "imagine having an exit strategy couldn't be me" },
	{ src = "MEMES", text = "day 400 of holding. the bag is heavy but so am i" },
	{ src = "MEMES", text = "technical analysis is just astrology for men in vests" },
	{ src = "MEMES", text = "he bought? dump it. he sold? pump it." },
	{ src = "TRAMP", text = "Had a fantastic lunch today. The best lunch, frankly." },
	{ src = "TRAMP", text = "Many people are saying things. I agree with some of them." },
	{ src = "TRAMP", text = "My watch is worth more than your entire firm." },
	{ src = "TRAMP", text = "Woke up. Still rich. Incredible." },
	{ src = "LCT",   text = "MARKETS MIXED AS TRADERS AWAIT DIRECTION" },
	{ src = "LCT",   text = "ANALYSTS DIVIDED ON OUTLOOK, AGAIN" },
	{ src = "LCT",   text = "EXCHANGE CONFIRMS SYSTEMS OPERATING NORMALLY" },
	{ src = "LCT",   text = "QUARTERLY REPORT DESCRIBED AS 'BROADLY IN LINE'" },
	{ src = "LCT",   text = "TRADING VOLUME UNCHANGED FROM YESTERDAY" },
}

-- ─────────────────────────────────────────────────────────────────────
-- RANDOM EVENT DEFINITIONS
--
-- Every event TELEGRAPHS before it lands. The gap between the warning and the
-- hit is the "oh no" moment, and in a shared-bank co-op it is the moment the
-- whole room reacts at once — which is the co-op payoff (DESIGN.md Q-A).
--
--   kind = "shock"   instant one-off move
--   kind = "ramp"    move applied over `duration`, optional partial recovery
--   kind = "drift"   changes global drift for the rest of the day
--   kind = "lock"    trading disabled for `duration`
--
-- `scope`: "all" every asset · "one" one random asset · "held" an asset the
-- party actually holds (falls back to "one") · or an explicit asset id.
-- ─────────────────────────────────────────────────────────────────────
Config.EVENTS = {
	{
		id = "FLASH_CRASH", label = "FLASH CRASH", kind = "ramp",
		scope = "all", magnitude = -0.075, duration = 20, recover = 0.45,
		weight = 10, minDay = 1,
		telegraph = "UNUSUAL SELLING PRESSURE DETECTED",
		headline  = "FLASH CRASH — EVERYTHING IS FALLING",
		blurb     = "Everything dumps, then claws back about half.",
		tint = "down",
	},
	{
		id = "SHORT_SQUEEZE", label = "SHORT SQUEEZE", kind = "ramp",
		scope = "BNN", magnitude = 0.155, duration = 12, recover = 0.15,
		weight = 8, minDay = 2, squeezeShorts = true,
		telegraph = "BORROW RATES ON BNN SPIKING",
		headline  = "SHORT SQUEEZE — BNN IS GOING VERTICAL",
		blurb     = "BNN rockets. Anyone short is about to find out.",
		tint = "up",
	},
	{
		id = "FED_SHOCK", label = "FED RATE SHOCK", kind = "drift",
		scope = "all", driftFlip = true, driftBoost = 2.2, duration = 0,
		weight = 7, minDay = 2,
		telegraph = "UNSCHEDULED CENTRAL BANK STATEMENT INCOMING",
		headline  = "RATE SHOCK — THE TREND JUST INVERTED",
		blurb     = "Global drift flips sign for the rest of the day.",
		tint = "warn",
	},
	{
		id = "WHALE_BUY", label = "WHALE BUY", kind = "shock",
		scope = "one", magnitude = 0.085, duration = 0,
		weight = 12, minDay = 1,
		telegraph = "A VERY LARGE ORDER IS SITTING ON THE BOOK",
		headline  = "WHALE BUY — SOMEONE HAS MORE MONEY THAN YOU",
		blurb     = "One asset spikes instantly.",
		tint = "up",
	},
	{
		id = "EXCHANGE_OUTAGE", label = "EXCHANGE OUTAGE", kind = "lock",
		scope = "all", magnitude = 0, duration = 15,
		weight = 6, minDay = 3,
		telegraph = "EXCHANGE REPORTING CONNECTIVITY ISSUES",
		headline  = "OUTAGE — YOU CANNOT CLOSE. GOOD LUCK.",
		blurb     = "Trading locked. Your open positions ride it out without you.",
		tint = "warn",
	},
	{
		id = "RUG_PULL", label = "RUG PULL", kind = "ramp",
		scope = "held", magnitude = -0.235, duration = 8, recover = 0.10,
		weight = 7, minDay = 3,
		telegraph = "INSIDERS ARE MOVING TOKENS TO AN EXCHANGE",
		headline  = "RUG PULL — THE FLOOR JUST LEFT",
		blurb     = "An asset you actually hold craters. Concentration punished.",
		tint = "down",
	},
	{
		id = "BULL_RUN", label = "BULL RUN", kind = "ramp",
		scope = "all", magnitude = 0.070, duration = 25, recover = 0.0,
		weight = 6, minDay = 1,
		telegraph = "BIDS STACKING UP ACROSS THE BOARD",
		headline  = "BULL RUN — EVERYTHING IS GOING UP",
		blurb     = "The rare gift. Do not waste it.",
		tint = "up",
	},
}

Config.EVENT_TELEGRAPH_TIME = 3.5  -- seconds of warning before an event lands
Config.EVENT_BANNER_HOLD    = 4.0  -- how long the party-wide alert stays up

-- ─────────────────────────────────────────────────────────────────────
-- SHOP
-- Spent from the SHARED bank, between days. Buying is a real gamble against
-- tomorrow's quota because the shop and the quota draw from the same pool.
-- Shady items generate Heat; clean items never do; cosmetics use persistent
-- CASH and can never touch the market (DESIGN.md §10a rule 3).
-- ─────────────────────────────────────────────────────────────────────
Config.SHOP_ITEMS = {
	-- ── SHADY (Bank, generates Heat) ──
	{ id = "INSIDER_TIP",   name = "Insider Tip",      cat = "shady", cost = 18_000, heat = "INSIDER_TIP",
	  desc = "Reveals the next headline before it fires.", consumable = true, uses = 1 },
	{ id = "PUMP_KIT",      name = "Pump & Dump Kit",  cat = "shady", cost = 45_000, heat = "PUMP_AND_DUMP",
	  desc = "Spike an asset you hold. Then it craters. Timing is yours.", consumable = true, uses = 1 },
	{ id = "SPOOF_BOT",     name = "Spoofing Bot",     cat = "shady", cost = 26_000, heat = "SPOOF_ORDERS",
	  desc = "Fake order-book pressure nudges price your way for 30s.", consumable = true, uses = 1 },
	{ id = "BOILER_ROOM",   name = "Boiler Room Line", cat = "shady", cost = 38_000, heat = "PUMP_AND_DUMP",
	  desc = "NPC cold-callers pump a stock you pick.", consumable = true, uses = 1 },
	{ id = "OFFSHORE",      name = "Offshore Account", cat = "shady", cost = 30_000, heat = "OFFSHORE_MOVE",
	  desc = "Shelters 25% of Bank from seizure on arrest.", consumable = false },
	{ id = "BRIBE",         name = "Regulator Bribe",  cat = "shady", cost = 52_000, heat = "BRIBE_REGULATOR",
	  desc = "Cuts Heat by 35. Is itself a crime, so it cuts both ways.", heatRelief = 35, consumable = true, uses = 1 },

	-- ── CLEAN (Bank, no Heat) ──
	{ id = "EXTRA_SLOT",    name = "Extra Position Slot", cat = "clean", cost = 22_000,
	  desc = "+1 concurrent open position.", consumable = false },
	{ id = "FAST_EXEC",     name = "Fast Execution",      cat = "clean", cost = 14_000,
	  desc = "Orders fill instantly. No confirm delay.", consumable = false },
	{ id = "INDICATORS",    name = "Chart Indicators",    cat = "clean", cost = 16_000,
	  desc = "Moving average and volatility bands on the chart.", consumable = false },
	{ id = "SECOND_MONITOR",name = "Second Monitor",      cat = "clean", cost = 28_000,
	  desc = "Watch two assets at once.", consumable = false },
	{ id = "COFFEE",        name = "Terrible Coffee",     cat = "clean", cost = 4_000,
	  desc = "+25% move speed for one day. Tastes like the carpet.", consumable = true, uses = 1 },
	{ id = "BIG_STEPS",     name = "Bigger Stake Steps",  cat = "clean", cost = 12_000,
	  desc = "Unlocks the larger stake increments.", consumable = false },
}

-- Cosmetics — persistent CASH only. Never Bank, never market-affecting.
Config.COSMETICS = {
	{ id = "MONEY_GUN",   name = "FLEX Money Gun",  cost = 25_000, kind = "tool",
	  desc = "Fires real money into the air. Does nothing. That is the point." },
	{ id = "SUIT_NAVY",   name = "Navy Pinstripe",  cost = 8_000,  kind = "outfit" },
	{ id = "SUIT_CREAM",  name = "Cream Double-Breasted", cost = 12_000, kind = "outfit" },
	{ id = "SHADES",      name = "Gold Aviators",   cost = 6_000,  kind = "accessory" },
	{ id = "WATCH",       name = "Obnoxious Watch", cost = 15_000, kind = "accessory" },
	{ id = "CIGAR",       name = "Celebration Cigar", cost = 5_000, kind = "tool" },
	{ id = "CHAMPAGNE",   name = "Champagne Bottle", cost = 9_000, kind = "tool" },
	{ id = "NAMEPLATE_GOLD", name = "Gold Nameplate", cost = 20_000, kind = "flair" },
}

-- ─────────────────────────────────────────────────────────────────────
-- PLACES  (see docs/NIGHT_BRIEF.md "The place architecture")
--
-- MENU is the front-end place: the office is a locked backdrop and the player
-- lives in a full-screen GUI (matchmaking, codes, lobby browser, shop,
-- leaderboards). GAME is the place you teleport into and actually walk around.
--
-- GAME = 0 means the second place has not been published yet. In that state
-- Party does NOT teleport: it starts the run in the current server instead, so
-- the whole loop stays playable as a single place. Fill in the real id and the
-- same button starts teleporting. Nothing else changes.
-- See docs/PUBLISH_SECOND_PLACE.md.
-- ─────────────────────────────────────────────────────────────────────
Config.PLACES = {
	MENU = 75778569375588,
	GAME = 0,
}

-- Studio cannot be trusted to report a meaningful PlaceId and cannot teleport
-- at all, so Studio play-tests force a role. "GAME" drops you straight onto the
-- floor; "MENU" lets you exercise the front-end.
Config.STUDIO_ROLE = "MENU"

-- ─────────────────────────────────────────────────────────────────────
-- PARTY / MATCHMAKING
-- Lobbies live in a MemoryStore SortedMap, not in any one server. A lobby is a
-- record, not a place — the party forms in the MENU place and then teleports
-- together into a reserved GAME server.
-- ─────────────────────────────────────────────────────────────────────
Config.PARTY = {
	CODE_LENGTH   = 6,
	-- No I/O/0/1: they are unreadable to someone typing a code off a friend's screen.
	CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789",

	REGISTRY_NAME = "BrokeStreetLobbies_v1",
	RECORD_TTL    = 120,  -- seconds before an unrefreshed lobby disappears
	HEARTBEAT     = 20,   -- host refresh interval
	POLL_INTERVAL = 1.0,  -- how often a member checks its record for launch
	BROWSE_LIMIT  = 24,   -- public lobbies listed at once
	LAUNCH_GRACE  = 6,    -- seconds members have to catch the launch before the host goes
}

-- ─────────────────────────────────────────────────────────────────────
-- INTERACTABLES  ("the funny stuff")
-- PG-13 cartoon greed. Money, ego and chaos — no vice. Each of these has to be
-- physically satisfying rather than a popup: the comedy is in watching it
-- happen in the room, in front of your friends.
-- ─────────────────────────────────────────────────────────────────────
Config.INTERACT = {
	MONEY_GUN = {
		FIRE_RATE     = 0.12,   -- seconds between bills
		BILLS_PER_SHOT= 3,
		BILL_LIFETIME = 12,
		MUZZLE_SPEED  = 38,
		SPREAD        = 0.35,
		MAX_BILLS     = 220,    -- hard cap so a squad cannot melt the server
	},
	CASH_COUNTER = {
		-- It really counts. Digits climb at a readable rate and the total is a
		-- real number, because a machine that fakes it is not funny twice.
		NOTES_PER_SECOND = 45,
		NOTE_VALUE       = 100,
		MAX_PER_FEED     = 250_000,
		RIFFLE_PITCH     = { 0.92, 1.08 },
	},
	NEWSPAPER = {
		-- Reads LIVE headlines from NewsService. The joke only lands because it
		-- is a genuine information channel — you can actually trade off the loo.
		HEADLINES_SHOWN = 3,
		PAGE_TURN_TIME  = 0.45,
	},
	HOOP = {
		BALL_LIFETIME = 25,
		SHOT_POWER    = 46,     -- a TAP (no charge) shoots at this, as it always did
		STREAK_RESET  = 8,      -- seconds of no score before the streak drops

		-- THE SHOT (owner, 2026-10-11: "actually being able to shoot the
		-- basketball and to put it in the trajectory"). Hold to charge, release
		-- to shoot; a dotted arc shows where it is going. The server clamps the
		-- power to MIN..MAX whatever the client says. At Workspace.Gravity
		-- 196.2 a 45-degree shot at 90 carries ~41 studs, about the office's
		-- width; the old fixed 46 topped out near 11.
		SHOT_MIN_POWER = 24,
		SHOT_MAX_POWER = 90,
		CHARGE_TIME    = 1.1,   -- seconds from empty to full; holding on runs it back down (ping-pong)
		TAP_TIME       = 0.14,  -- a release quicker than this is a tap: SHOT_POWER, no charge
		ARC_LIFT       = 0.55,  -- added to the aim's Y before normalising: look AT the hoop and it still arcs
		SHOT_COOLDOWN  = 0.35,  -- per player; the ball leaving the hand is the real limit
		PREVIEW_SHARE  = 0.6,   -- how much of the arc the dots draw: enough to aim, not a solved shot
		PREVIEW_DOTS   = 26,

		-- WHERE IT WAS SCORED FROM. Horizontal studs from the shooter's feet at
		-- release to the rim centre, first tier whose `max` is above it wins.
		-- `say` is the everyone-else toast ("<NAME> HIT A THREE FROM 21 STUDS").
		TIERS = {
			{ max = 8,         label = "LAYUP",         say = "SANK A LAYUP" },
			{ max = 16,        label = "MID-RANGE",     say = "HIT A JUMPER" },
			{ max = 28,        label = "THREE-POINTER", say = "HIT A THREE" },
			{ max = 45,        label = "DEEP THREE",    say = "HIT A DEEP THREE" },
			{ max = math.huge, label = "HALF-COURT",    say = "HIT ONE FROM HALF-COURT" },
		},

		-- THE BONUS (owner, 2026-10-11: "just provides better luck"). A make
		-- from LUCK_MIN_DIST or further opens a Fortune luck window (the bull's
		-- odds on two-sided events, without the bull's louder day):
		--   seconds = LUCK_BASE + LUCK_PER_STUD * (dist - LUCK_MIN_DIST), <= LUCK_MAX
		-- Only while TRADING (the bell clears luck anyway). Each lucky make by
		-- the same player inside LUCK_WINDOW multiplies the next by LUCK_DECAY,
		-- and anything under LUCK_MIN_GRANT is not granted at all — layups and
		-- a spammed corner three cannot keep the window open forever.
		LUCK_MIN_DIST  = 8,
		LUCK_BASE      = 20,
		LUCK_PER_STUD  = 2.5,
		LUCK_MAX       = 120,
		LUCK_WINDOW    = 90,
		LUCK_DECAY     = 0.5,
		LUCK_MIN_GRANT = 5,

		-- the shooter's replay: the ball's real path, slowed, from the side
		CINE_MIN_DIST  = 8,     -- no replay for layups (nothing to see)
		CINE_SLOWMO    = 1.7,   -- replay time = flight time x this, clamped below
		CINE_MIN_TIME  = 1.0,
		CINE_MAX_TIME  = 1.8,
		CINE_HOLD      = 0.35,  -- held on the net after the ball drops through
	},
	SHREDDER = {
		SHRED_TIME    = 1.6,
		HEAT_RELIEF   = 3,      -- destroying evidence genuinely helps, a little
		CONFETTI      = 26,
	},
	DESK_FLIP = {
		COOLDOWN      = 12,
		IMPULSE       = 55,
		RESET_AFTER   = 6,      -- desk rights itself; the office must stay usable
	},
	CHAMPAGNE = { SPRAY_TIME = 3.0, PARTICLES = 90 },
	CIGAR     = { PUFF_TIME = 2.2 },
}

-- ─────────────────────────────────────────────────────────────────────
-- LOADING SCREEN
-- Tips rotate while real assets preload. Progress is measured, never faked.
-- ─────────────────────────────────────────────────────────────────────
Config.LOADING_TIPS = {
	"You all share one bank account. Choose your friends carefully.",
	"News breaks about four seconds before the price moves. That gap is the game.",
	"Only some of the feed is real. Trading Memes has never been right once.",
	"Leverage does not make you smarter. It makes you louder.",
	"Liquidation only takes the position's margin. You will survive. Probably.",
	"Clean trading generates zero Heat. Heat is always a choice you made.",
	"The elevator only dings for one reason.",
	"Shop money and quota money are the same money.",
	"The quota goes up every single day. It does not care how you feel.",
	"Gold goes up when the world goes wrong.",
	"If everyone buys the same asset, everyone loses together.",
	"The money gun does absolutely nothing. Buy it anyway.",
}

Config.LOADING = {
	MIN_TIME      = 2.2,   -- never flash past; the splash is part of the game
	TIP_INTERVAL  = 3.4,
	FADE_TIME     = 0.6,
}

-- ─────────────────────────────────────────────────────────────────────
-- UI PALETTE  (docs/DESIGN_SYSTEM.md §2 — screens + overlay)
-- Green is always up/good, red always down/loss/arrest, gold always money or
-- focus. Never spend those three decoratively.
-- ─────────────────────────────────────────────────────────────────────
Config.UI = {
	BG     = Color3.fromRGB(11, 15, 23),
	PANEL  = Color3.fromRGB(18, 24, 36),
	LINE   = Color3.fromRGB(34, 44, 62),
	INK    = Color3.fromRGB(228, 236, 248),
	DIM    = Color3.fromRGB(124, 142, 168),
	UP     = Color3.fromRGB(46, 204, 64),
	DOWN   = Color3.fromRGB(231, 76, 60),
	FLAT   = Color3.fromRGB(150, 165, 185),
	ACCENT = Color3.fromRGB(245, 179, 1),
	WARN   = Color3.fromRGB(230, 113, 35),
	LED_UP   = Color3.fromRGB(60, 240, 90),
	LED_DOWN = Color3.fromRGB(255, 72, 64),
	LED_INK  = Color3.fromRGB(246, 250, 255),
	GUTTER = 12,
	RADIUS = 8,
}

-- ─────────────────────────────────────────────────────────────────────
-- SOUND
--
-- A first pass only. docs/DESIGN_SYSTEM.md §6 specifies a fuller palette —
-- a two-note rise on a profitable close, brass when the quota is met, one long
-- low note on collapse, and a ticking that speeds up as Heat climbs. Those four
-- want composed audio rather than library picks and are NOT built.
--
-- What is here is the set that could be sourced honestly. Every id below was
-- loaded and confirmed to play in this place before being written down —
-- Roblox's audio privacy rules silently block a lot of third-party audio inside
-- someone else's experience, so an unverified id is worse than no id at all.
-- Anything added here must be verified the same way.
--
-- THE DING IS SPECIAL. DESIGN_SYSTEM §6 calls it the most important sound in
-- the game: it is the sound of someone getting arrested, and it stops meaning
-- that the instant anything else uses it. Do not reuse ELEVATOR_DING.
Config.SOUNDS = {
	ELEVATOR_DING = { id = 120506509943073, volume = 1.00, why = "Elevator door chime 2" },
	LIQUIDATION   = { id = 9113437465,      volume = 0.85, why = "dull thunk, no musical sting (§6)" },
	DESK_FLIP     = { id = 9113437538,      volume = 0.90, why = "Pro Sound Effects — wall impact" },
	PAPER         = { id = 9114409576,      volume = 0.70, why = "shredder, cash riffle, shuffling" },
	PAGE_TURN     = { id = 9118834542,      volume = 0.60, why = "the newspaper" },
}

-- Interface and trading one-shots, played non-positionally by
-- src/client/UI/Sfx.luau and scaled by the player's SOUND EFFECTS slider.
-- Lifted from Andrew's previous game (same Roblox account, so its uploads
-- play here — audio privacy only blocks OTHER owners' audio). `from` is the
-- name it had there. An id of 0 is a slot waiting for audio: it plays nothing.
-- TODO(audio): HOVER is the old game's UI hover, which lived in a Sounds
-- constants module that was not in the exported source.
Config.UI_SOUNDS = {
	HOVER        = { id = 10066931761,     volume = 0.30, from = "Roblox official — RBLX UI Hover 01 (old game's hover was not exported)" },
	CLICK        = { id = 128677268887390, volume = 0.55, from = "GameSFX.CLICK" },
	BACK         = { id = 128677268887390, volume = 0.45, from = "GameSFX.CANCEL" },
	OPEN_TRADE   = { id = 125679191377265, volume = 0.60, from = "GameSFX.PLACE" },
	-- Closing a trade picks a tier by |net| as a fraction of today's quota, so
	-- the sounds keep meaning something as quotas grow (see WIN_TIERS below).
	WIN_S        = { id = 71300913064211,  volume = 0.65, from = "GameSFX.SELL — clinking coins" },
	WIN_M        = { id = 120891770644830, volume = 0.70, from = "cash-register-sound-fx" },
	WIN_L        = { id = 101396758527961, volume = 0.75, from = "Cash Register Cha Ching (HD)" },
	WIN_XL       = { id = 85061409828092,  volume = 0.80, from = "old game 'epic' reveal — layered over WIN_L" },
	LOSS_S       = { id = 98697463798750,  volume = 0.45, from = "GameSFX.PICKUP" },
	LOSS_M       = { id = 87519554692663,  volume = 0.55, from = "ui-simple-negative-error" },
	LOSS_L       = { id = 97861773515321,  volume = 0.60, from = "Lose Arcade" },
	LIQUIDATED   = { id = 9113437465,      volume = 0.85, from = "Config.SOUNDS.LIQUIDATION" },
	PURCHASE     = { id = 96365865543913,  volume = 0.65, from = "GameSFX.PURCHASE" },
	NEWS         = { id = 17208361335,     volume = 0.35, from = "Roblox official — GUI Notification High" },
	MARKET_EVENT = { id = 99514204577460,  volume = 0.70, from = "GameSFX.MUTATION" },
	FORTUNE_GOOD = { id = 124170098725386, volume = 0.70, from = "old game 'mythic' reveal" },
	FORTUNE_BAD  = { id = 135883371098268, volume = 0.75, from = "old game dramatic whoosh" },
	BULL         = { id = 126592826812251, volume = 0.60, from = "Legendary reveal stinger" },
	QUOTA_MET    = { id = 100247013730276, volume = 0.70, from = "ClaimSound" },
	DAY_WON      = { id = 126592826812251, volume = 0.70, from = "Legendary reveal stinger" },
	-- 2026-10-11, the hoop. HOOP_STAMP borrows ClaimSound (QUOTA_MET) for the
	-- shooter's "THREE-POINTER" stamp until she picks one; HOOP_SWISH is an
	-- empty slot (no verified swish/net clip in this place) — the positional
	-- PING at the rim still plays for everyone meanwhile.
	HOOP_STAMP   = { id = 100247013730276, volume = 0.55, from = "ClaimSound (borrowed from QUOTA_MET) — ask her" },
	HOOP_SWISH   = { id = 0,               volume = 0.60, from = "TODO(audio): a net swish" },
}

-- Win/loss tier edges, as a fraction of TODAY'S quota: under S_MAX is small,
-- under M_MAX medium, under L_MAX large, above that extra-large (wins only).
Config.MONEY_SOUND_TIERS = { S_MAX = 0.05, M_MAX = 0.25, L_MAX = 0.75 }

-- ─────────────────────────────────────────────────────────────────────
-- FORTUNE EVENTS  (owner's design, 2026-09-27)
--
-- Firm-wide things that happen TO the firm, not to the market: a client wires
-- a thank-you, the SEC walks into the lobby, last night's yacht bill arrives.
-- Each one rolls blessing-or-curse at GOOD_CHANCE, so they are a gamble, not
-- a reward. Rubbing the bull (once per firm per day, however many times it
-- is rubbed) multiplies how OFTEN they happen by BULL_MULT — it makes the day
-- louder in both directions, it does not make it luckier.
--
-- Every event carries its own reason. "An office party tab" with no story is
-- a random tax; "the yacht party invoice from Saturday" is a joke you pay for.
-- Amounts are fractions of TODAY'S quota so they scale with the run.
-- ─────────────────────────────────────────────────────────────────────
Config.FORTUNE = {
	PER_DAY = 1.2,        -- expected events in a 300s day at Broker, before the bull
	BULL_MULT = 2.0,      -- the bull's multiplier on that rate, for the rest of the day
	GOOD_CHANCE = 0.5,    -- blessing vs curse; the bull does NOT change this
	MIN_GAP = 35,         -- seconds between two fortune events
	QUIET_START = 20,     -- no events in the first / last seconds of the day
	QUIET_END = 15,
	TELEGRAPH = 4,        -- seconds of "something is happening" before it lands
}

-- kind: which effect Fortune.luau applies. amount: fraction of today's quota
-- (money kinds), heat source key (heat kinds), or a number the kind documents.
Config.FORTUNE_EVENTS = {
	-- ── blessings ──────────────────────────────────────────────────────
	{ id = "CLIENT_TIP", good = true, kind = "bank", amount = 0.08,
		label = "BONUS WIRE", telegraph = "A WHALE CLIENT IS ON LINE ONE",
		headline = "A GRATEFUL CLIENT WIRES A THANK-YOU",
		blurb = "Your call on his portfolio made him a fortune. He is sharing." },
	{ id = "FEE_HOLIDAY", good = true, kind = "fees", amount = 0, duration = 60,
		label = "FEE HOLIDAY", telegraph = "YOUR CLEARING BROKER LOST A BET",
		headline = "NO TRADING FEES FOR 60 SECONDS",
		blurb = "He bet your desk could not hit quota. Now he eats your fees." },
	{ id = "PARACHUTE", good = true, kind = "parachute",
		label = "GOLDEN PARACHUTE", telegraph = "A CALL FROM ZURICH",
		headline = "YOUR NEXT LIQUIDATION IS ON THE SWISS",
		blurb = "A banker who owes the firm a favour will cover one blow-up today." },
	{ id = "HOT_HAND", good = true, kind = "winBonus", amount = 0.15, duration = 45,
		label = "THE FLOOR IS CHANTING", telegraph = "SOMEONE STARTED THE CHEST THUMP",
		headline = "+15% ON EVERY WINNING CLOSE FOR 45s",
		blurb = "The whole floor is chanting. Nobody can miss right now." },
	{ id = "LOST_FILE", good = true, kind = "heatDown", amount = 15,
		label = "PAPERWORK MIRACLE", telegraph = "THE SEC CALLED — WRONG NUMBER",
		headline = "THE SEC MISFILED YOUR CASE",
		blurb = "Somebody in Washington spilled coffee on the right folder. Heat -15." },
	-- ── curses ─────────────────────────────────────────────────────────
	{ id = "SEC_LOBBY", good = false, kind = "heat", amount = "SEC_AUDIT",
		label = "SEC IN THE LOBBY", telegraph = "RECEPTION SAYS 'A MAN IN A GREY SUIT'",
		headline = "AN SEC AGENT IS ASKING QUESTIONS",
		blurb = "He wants to see last quarter's trade logs. Everybody act normal." },
	{ id = "YACHT_BILL", good = false, kind = "bank", amount = -0.06,
		label = "THE YACHT BILL", telegraph = "AN INVOICE JUST HIT THE FAX",
		headline = "SATURDAY'S YACHT PARTY INVOICE ARRIVED",
		blurb = "The ice sculpture alone was more than an intern's salary." },
	{ id = "MARGIN_HIKE", good = false, kind = "leverage", amount = 10, duration = 45,
		label = "MARGIN HIKE", telegraph = "THE CLEARING FIRM IS NERVOUS",
		headline = "MAX LEVERAGE x10 FOR 45 SECONDS",
		blurb = "Another desk blew up yesterday. The clearing firm is tightening up." },
	{ id = "FAT_FINGER", good = false, kind = "fatFinger", amount = 0.5,
		label = "FAT FINGER", telegraph = "THE NEW INTERN HAS A KEYBOARD",
		headline = "THE INTERN HALF-CLOSED YOUR BIGGEST TRADE",
		blurb = "He meant to fetch coffee. He hit SELL instead. At the worst price." },
	{ id = "NOISE_COPS", good = false, kind = "lock", amount = "NOISE_COMPLAINT", duration = 10,
		label = "COPS AT THE DESK", telegraph = "TWO OFFICERS AT RECEPTION",
		headline = "NOISE COMPLAINT — FLOOR FROZEN 10s",
		blurb = "Someone hired a marching band for a Tuesday. Nobody trades until the cops leave." },
}

-- ─────────────────────────────────────────────────────────────────────
-- DESK CALLS — the phone rings, a shady guy talks, you decide.
-- Scripts: src/shared/PhoneCalls.luau. Whether a call turns out good or bad
-- is rolled by the server AFTER you choose, at GOOD_CHANCE — the dialogue
-- never tells you (owner's design, 2026-09-27). Money is a fraction of
-- today's quota.
-- ─────────────────────────────────────────────────────────────────────
Config.DESK_CALLS = {
	GAP_MIN = 45, GAP_MAX = 80, -- seconds between calls during trading
	FIRST_AFTER = 25,           -- no call in the opening seconds
	RING_TIME = 15,             -- unanswered after this = missed
	CARD_TIME = 20,             -- seconds to decide once answered
	GOOD_CHANCE = 0.5,
	TIP_MOVE = 0.035,           -- the move a tip is about (either direction)
	TIP_DELAY = 6,
	PITCH_STAKE = 0.04, PITCH_RETURN = 2.5, PITCH_DELAY = 25,
	FAVOR_COST = 0.03, FAVOR_DELAY = 20,
	WARNING_COST = 0.02,
	RING_SOUND = 9117305259,    -- Pro Sound Effects: electronic phone, two-tone pulsing ring
}

-- How far the ding carries. The whole floor must hear it, and the floor is
-- 110 x 96 studs, so this is deliberately generous.
Config.DING_RANGE = 140

-- ─────────────────────────────────────────────────────────────────────
-- THE HANDHELD PHONE — src/client/UI/Phone.luau. GTA-style: the top strip
-- peeks up from the bottom-right corner at all times; P or a click slides
-- the whole phone up. Sizes are pixels at a 1393x841 window; below that the
-- phone scales down to fit.
-- ─────────────────────────────────────────────────────────────────────
Config.PHONE = {
	KEY = Enum.KeyCode.P,
	W = 320, H = 600,        -- whole handset, bezel included
	PEEK = 74,               -- how much shows while it is put away
	MARGIN = 20,             -- gap to the screen edge when open
	OPEN_TIME = 0.32, CLOSE_TIME = 0.22,
	MAX_POSTS = 30, MAX_MESSAGES = 30, MAX_CALLS = 20,
	NEW_TAG_TIME = 8,        -- seconds a feed post wears NEW!
	SPARK_POINTS = 30,       -- MARKET app: samples per sparkline
	SPARK_SAMPLE = 2,        -- seconds between samples (30 x 2 = last minute)

	--[[
		THE PHONE SHOWS MARKET TIME, NOT YOUR TIME.

		A phone in a Wall Street game showing the player's own wall clock is
		the single fastest way to break the fiction — you glance down mid-day
		and it says 11:47pm. So the clock runs on the session instead: the
		trading phase IS the market session, stretched from the opening bell
		to the close, and every other phase sits where it would really sit
		either side of it.

		Minutes since midnight. The trading day is 300 real seconds standing
		in for 6.5 market hours, so the phone clock runs at roughly 78x.
	]]
	CLOCK = {
		LOBBY      = { 540, 540 },    -- 9:00, parked; nothing has started
		PREP       = { 545, 570 },    -- 9:05 -> the 9:30 opening bell
		TRADING    = { 570, 960 },    -- 9:30 -> 4:00 close
		SETTLEMENT = { 960, 968 },    -- the tape settles
		DEBRIEF    = { 968, 980 },    -- whose fault it was
		SHOP       = { 980, 1080 },   -- 4:20 -> 6:00, after hours
		COLLAPSE   = { 1080, 1080 },  -- 6:00 and the lights are off
	},
	-- Day 1 is a Monday. Five trading days to a week, so day 6 is a Monday
	-- again — the phone never shows a market open on a Saturday.
	WEEKDAYS = { "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY" },
}

-- ─────────────────────────────────────────────────────────────────────
-- SET PIECES — src/server/Services/SetPieces.luau.
-- Three fortune events get a body in the room instead of only a banner.
-- Purely cosmetic: nothing here touches a price, the Bank or Heat. The
-- staging geometry (where the lift is, where "reception" is) is measured
-- against the placed floor and lives in that module, not here — only the
-- numbers somebody might want to TUNE are below.
-- ─────────────────────────────────────────────────────────────────────
Config.SET_PIECES = {
	SEC = {
		WALK_SPEED = 8,      -- unhurried on purpose; he is not in a rush
		STAND      = 8,      -- seconds on the floor, split across the desks
	},
	COPS = {
		WALK_SPEED = 9,
		-- The freeze is 10s (FORTUNE_EVENTS NOISE_COPS.duration). They leave
		-- on Fortune's "end" beat; MAX_STAY is only the failsafe for a beat
		-- that never arrives, so it is comfortably longer than the freeze.
		MAX_STAY   = 24,
	},
	BROADCAST = {
		SOURCE   = "TRAMP",  -- the only source that gets the podium
		MIN_MOVE = 0.05,     -- "big": a signal that moves something >= 5%
		COOLDOWN = 45,       -- seconds between broadcasts, whatever lands
		HOLD     = 9,        -- seconds the TV stays on the podium
	},
}

-- ─────────────────────────────────────────────────────────────────────
-- THE RUN — how long a run is, and what it means to finish one.
--
-- Until now a run had no end except failure: Round looped
-- PREP -> TRADING -> SETTLEMENT -> DEBRIEF -> SHOP -> PREP forever and the
-- only exit was COLLAPSE. There was no victory, no day cap, and no screen
-- that said you had done it — every run any player ever had ended in a loss
-- by construction.
--
-- Difficulty now decides how long you have to survive, which is the second
-- thing it says after how violent the market is. Andrew's call
-- (2026-09-27): easy is about five days, the tier above is about a week,
-- and the two above that climb from there rather than going open-ended, so
-- that every difficulty has a finish line you can actually reach.
--
-- Keyed by difficulty ID rather than added as a field on DIFFICULTIES
-- because another lane is editing that table; this block is append-only.
-- ─────────────────────────────────────────────────────────────────────
Config.PHASE.CASHOUT = "CASHOUT"        -- you made it to the last bell
Config.PHASE_DURATION.CASHOUT = 22      -- longer than COLLAPSE: winning gets a beat

Config.RUN = {
	DAYS = {
		Intern       = 5,    -- a working week
		Broker       = 7,
		Shark        = 10,
		WolfOfWallSt = 14,
	},
	DEFAULT_DAYS = 7,        -- any difficulty id not listed above

	--[[
		Surviving to the last bell pays more than being carried out on day
		four with the same number of days behind you. Without this the
		optimal play on a long run is to stop trying once the next quota is
		clearly out of reach, because a collapse pays exactly the same.
		Applied in Save:awardRun to the whole payout, after payoutMult.
	]]
	SURVIVED_MULT = 1.6,
}

-- ─────────────────────────────────────────────────────────────────────
-- MARGIN TIERS — the desk gives you size OR leverage, never both.
--
-- This is how every real leveraged exchange works: maximum leverage steps
-- DOWN as position size steps up, because a bigger position is harder to
-- unwind. It is not a game rule bolted on to stop an exploit; it is the
-- rule, and stating it out loud is what makes the limit legible instead of
-- being a slippage cliff you discover by falling off it.
--
-- WHY THIS EXISTS (measured 2026-09-27, bank $1,000,000):
--
--   stake     lev   notional      opens at   verdict
--   $20,000   x100  $2,000,000     -86%      one tick from death
--   $25,000   x100  $2,500,000    -106%      DEAD ON ARRIVAL
--   $50,000   x100  $5,000,000    -204%      DEAD ON ARRIVAL
--   $100,000  x50   $5,000,000    -102%      DEAD ON ARRIVAL
--
-- Slippage is charged per $1M of notional and paid both on the way in and
-- at the mark, so cost grows with the SQUARE of size. Past a certain
-- notional a position is already through the liquidation threshold the
-- instant it fills. The old rules happily accepted those orders, took the
-- whole margin, and closed the position on the next tick with no way for
-- the player to react. That is a worse experience than the exploit it was
-- put there to prevent.
--
-- Ceilings are on NOTIONAL, in dollars, not on a multiple of the Bank,
-- because slippage is driven by absolute size — this is about how much of
-- this market you are trying to move, not how rich you are. Tuned so the
-- worst legal opening drawdown at any rung is about a quarter of margin.
-- ─────────────────────────────────────────────────────────────────────
Config.MARGIN_TIERS = {
	{ maxNotional =    500_000, maxLeverage = 100 },
	{ maxNotional =  1_000_000, maxLeverage =  50 },
	{ maxNotional =  2_500_000, maxLeverage =  25 },
	{ maxNotional =  6_000_000, maxLeverage =  10 },
	{ maxNotional = math.huge,  maxLeverage =   5 },
}

--[[
	The backstop, in case the tiers are ever re-tuned into a hole.

	A position may not be opened if the spread and slippage on the fill would
	already put it this close to liquidation. Expressed as a fraction of the
	distance to the liquidation threshold: 0.5 means an order is refused if
	the fill alone eats half the room the position had to lose.

	This should never fire while MARGIN_TIERS is sane. It firing is a bug
	report, which is why it says so in the rejection message.
]]
Config.MAX_OPEN_DRAWDOWN_FRAC = 0.5

--[[
	The most leverage the desk will write against a stake of this size.

	Lives in Config, not in Trade, because the TERMINAL has to ask the same
	question to grey out the chips you cannot pick. A limit the client does
	not know about is a limit the player discovers by being refused, which is
	the exact failure this replaced. Trade delegates here; the server is still
	the authority, it just is not a second copy of the arithmetic.
]]
function Config.maxLeverageForStake(margin: number): number
	local tiers = Config.MARGIN_TIERS
	if not tiers or margin <= 0 then return Config.LEVERAGE_LADDER[#Config.LEVERAGE_LADDER] end
	local best = 0
	for _, l in ipairs(Config.LEVERAGE_LADDER) do
		local notional = margin * l
		for _, t in ipairs(tiers) do
			if notional <= t.maxNotional then
				if l <= t.maxLeverage and l > best then best = l end
				break
			end
		end
	end
	-- a stake so large no tier allows leverage is still tradeable unlevered
	return best > 0 and best or (Config.LEVERAGE_LADDER[1] or 1)
end

-- ─────────────────────────────────────────────────────────────────────
-- THE MARKET'S VOLUME KNOB
--
-- Set here rather than inside Config.MARKET so the retune is one visible
-- line rather than a diff scattered through a block another lane may be
-- editing. MarketModel reads it as M.VOL_GAIN.
--
-- 1.0 is the market as it behaved until 2026-09-27, which had never been
-- calibrated against its own design target. Measured then:
--
--                        |close-open|   day range   typical 8s move
--   as shipped (1.00)        4.98%        17.2%          ~9%
--   TARGET (DESIGN.md §4)    1-2%          3-6%      well under a headline
--   0.25                     1.51%         3.9%         0.28%
--
-- The number that actually mattered is the last column. A news headline is
-- worth 3-6% of an asset; at gain 1.0 the market moved 8-12% in any given
-- eight seconds, so a headline was SMALLER THAN THE NOISE IT ARRIVED IN and
-- DESIGN.md §5's whole signal-versus-noise pillar could not function.
-- Measured, a +3% headline against a 30-second no-news control:
--
--   gain 1.00   news +3.33%   no-news control 1.87%   ratio 1.8x
--   gain 0.25   news +2.59%   no-news control 0.36%   ratio 7.3x
--
-- Downstream, leverage became playable again without touching the ladder:
-- x25 went from liquidating 49% of the time inside twenty seconds to 2%,
-- x50 from 76% to 17%. x100 still liquidates 64% of the time and that is
-- left alone deliberately — at x100 a 0.9% move against you is fatal and
-- the 99th-percentile eight-second move is 1.6%, so it remains exactly the
-- lottery ticket it is sold as.
--
-- Raising this makes the market louder relative to the news. That ratio is
-- the thing being tuned; the day range is just how it is measured.
-- ─────────────────────────────────────────────────────────────────────
Config.MARKET.VOL_GAIN = 0.25

--[[
	DEAD, KEPT ONLY SO A READER LOOKING FOR IT FINDS THIS NOTE.

	Config.VOLATILITY_SCALE above is read by exactly one thing in the entire
	game — a chart-scale estimate in client/UI/Terminal.luau — and has never
	been read by MarketModel at all. Changing it does nothing to the market.
	The per-asset `volatility` fields are likewise only used as RATIOS against
	MarketModel's ASSET_VOL_REF, so scaling them together does nothing either.

	The live dial is Config.MARKET.VOL_GAIN, immediately above.
]]

-- ─────────────────────────────────────────────────────────────────────
-- EVENT SEVERITY AND THE DAY RAMP
--
-- Andrew, 2026-09-27: day one should not be able to hurt you, day two
-- only mildly, and the worst things should be held back until a run has had
-- time to become a run.
--
-- Two tables could not do this before. `Config.EVENTS` rows carry `minDay`
-- and `weight`; `Config.FORTUNE_EVENTS` rows carry a bare `good` boolean and
-- nothing else. So half the events were day-gated, half were not, and from
-- the player's seat the two are indistinguishable — which is most of why an
-- event could fire and leave nobody able to say what had happened.
--
-- Severity lives here rather than as a field on each row for two reasons:
-- the whole ladder is readable in one place, which is the only way to keep
-- it consistent; and both tables get the same treatment without either of
-- them being edited by this lane.
--
--   0  not harmful. Never gated. Blessings, and market moves that are only
--      bad if you happened to be on the wrong side of them.
--   1  MINOR    costs a little, or restricts you, but never takes the wheel
--   2  SERIOUS  real money, or a real restriction you cannot trade around
--   3  MAJOR    a large chunk of the bank, or your agency, removed outright
--
-- Every event id in both tables must appear here. Both services warn at
-- startup for anything missing, because an unclassified harmful event would
-- silently become ungated and land on day one.
-- ─────────────────────────────────────────────────────────────────────
Config.EVENT_TIERS = {
	-- ── fortune: blessings ──
	CLIENT_TIP      = 0,
	FEE_HOLIDAY     = 0,
	PARACHUTE       = 0,
	HOT_HAND        = 0,
	LOST_FILE       = 0,

	-- ── fortune: curses ──
	MARGIN_HIKE     = 1,  -- max leverage x10 for 45s. Restricts; takes nothing.
	SEC_LOBBY       = 1,  -- Heat only, and Heat is a slow burn you can work off.
	YACHT_BILL      = 2,  -- -6% of today's quota, straight out of the Bank.
	NOISE_COPS      = 2,  -- 10s of a 300s day frozen, plus Heat. You cannot react.
	FAT_FINGER      = 3,  -- half-closes your BIGGEST position at the worst price.

	-- ── market ──
	WHALE_BUY       = 0,  -- +8.5% on one asset. A gift, unless you were short it.
	BULL_RUN        = 0,  -- +7% across the board, and it holds.
	FED_SHOCK       = 2,  -- flips the drift and doubles it: every trend betrays you.
	FLASH_CRASH     = 2,  -- -7.5% on everything, though 45% of it comes back.
	SHORT_SQUEEZE   = 2,  -- +15.5% on BNN and it hunts shorts specifically.
	EXCHANGE_OUTAGE = 3,  -- 15 seconds unable to trade at all. No agency.
	RUG_PULL        = 3,  -- -23.5% on an asset you are HOLDING. The worst thing here.
}

-- The ramp: the worst tier allowed to fire on a given day.
-- Index is the day; anything past the end uses the last entry.
Config.EVENT_RAMP = { 0, 1, 2, 2, 3 }

--[[
	Difficulty reaches full severity sooner, by shifting the day the ramp is
	read at. Wolf on day 3 is read as day 5 and can therefore see MAJOR
	events; Intern on day 5 is read as day 4 and never sees one at all, which
	is the correct shape for a five-day easy mode.

	Keyed by difficulty id rather than added to Config.DIFFICULTIES for the
	same reason the day caps were: this block is append-only.
]]
Config.EVENT_RAMP_SHIFT = {
	Intern       = -1,
	Broker       =  0,
	Shark        =  1,
	WolfOfWallSt =  2,
}

-- The worst tier allowed right now. Both Fortune and Events call this, so
-- the two pipelines cannot drift apart on what day 2 means.
function Config.maxEventTier(day: number, difficultyId: string?): number
	local real = math.max(math.floor(tonumber(day) or 1), 1)
	--[[
		DAY ONE IS ALWAYS SAFE, on every difficulty, and the shift may not
		reach it. Without this clamp Shark starts at MINOR and Wolf starts at
		SERIOUS on the very first day, which is exactly the thing the ramp was
		asked to stop: "don't make any negative events come on day one".
		Difficulty decides how fast it gets bad AFTER that, not whether the
		first day can bite.
	]]
	if real == 1 then return 0 end
	local shift = Config.EVENT_RAMP_SHIFT[tostring(difficultyId or "")] or 0
	local d = math.max(real + shift, 1)
	local ramp = Config.EVENT_RAMP
	return ramp[math.min(d, #ramp)] or 0
end

-- nil means "nobody classified this", which is a bug, not a zero.
function Config.eventTierOf(id: string?): number?
	return Config.EVENT_TIERS[tostring(id or "")]
end

-- ─────────────────────────────────────────────────────────────────────
-- THE INTERNS  (see the block of the same name in Services/SetPieces.luau)
-- A purely cosmetic fortune event: a swarm of knee-high interns sprints
-- across the floor and leaves. `kind` is one Fortune does not recognise, so
-- _land falls straight through to the announcement and touches nothing.
--
-- Appended with table.insert rather than written into FORTUNE_EVENTS above
-- because that table belongs to another lane. Tier 0 in EVENT_TIERS, so it
-- can fire on day one — a day one with nothing in it is not a gentle day,
-- it is a dead one, and this is the least harmful thing in the game.
-- ─────────────────────────────────────────────────────────────────────
table.insert(Config.FORTUNE_EVENTS, {
	id = "INTERN_SWARM", good = true, kind = "cosmetic",
	label = "THE INTERNS",
	telegraph = "SOMETHING IS HAPPENING IN THE STAIRWELL",
	headline = "THE INTERNS ARE LOOSE ON THE FLOOR",
	blurb = "Nobody knows who let them out. Nobody is going to admit it.",
})
Config.EVENT_TIERS.INTERN_SWARM = 0

Config.SET_PIECES.INTERNS = {
	COUNT   = 6,    -- capped at 8 in SetPieces however many times it is asked
	SECONDS = 14,
}

-- ─────────────────────────────────────────────────────────────────────
-- THE SHADY TICKERS
--
-- Owner, 2026-09-27: two more assets below the honest ten, "one somewhat
-- shady and the other super duper shady", that "could go up or down in a
-- vertical matter", more profitable but with "a lot higher chance" of
-- going wrong.
--
-- There is nothing illegal a Roblox game can let you do, and that is not
-- what this is for. What it is for is the FEELING — the one asset on the
-- board that you know you should not be holding, and hold anyway.
--
-- THE SPINE IS HEAT, NOT PRICE. These accrue Heat while you HOLD them, per
-- second, scaled by how much of the Bank is in the position. Sitting on one
-- is the crime. That runs straight into the Heat -> arrest pipeline that
-- already exists, and it turns the decision from "do I click it" into "how
-- long do I dare", which is a much better question.
--
-- THE SHAPE is flat-flat-flat-VERTICAL, both directions. Built out of
-- machinery that already existed and had never been pushed: a very LOW
-- `volatility` (so the tape does nothing most of the time, quieter even
-- than GOLD) against a high `burstWeight` and `burstMult` (so when a burst
-- does land it lands here, and it is enormous). `T.BURST_UP_CHANCE` is 0.48,
-- so up and down are near enough a coin flip — vertical, either way, as
-- asked.
--
-- THE EDGE IS REAL. Positive `drift` on both, larger on the worse one, so
-- holding is genuinely correct on average. The game bills you in Heat for
-- being right.
-- ─────────────────────────────────────────────────────────────────────
table.insert(Config.ASSETS, {
	id = "BLDG", name = "Steadman Holdings",
	color = Color3.fromRGB(120, 168, 120),
	startPrice = 48.20,
	-- quieter than GOLD (0.0011), the quietest honest asset
	volatility = 0.0009,
	-- drift is deliberately almost nothing. The edge comes from the burst
	-- LEAN below, not from a steady climb: a drift draws the straight
	-- diagonal line the owner objected to on the honest assets.
	drift = 0.00002,
	newsSensitivity = 0.40,   -- the wire barely covers it
	beta = 0.25,              -- and it does not move with the market
	shady = 1,
	burstWeight = 8, burstMult = 20, burstUp = 0.59, burstRamp = 2.2,
	burstPermanence = 0.55,   -- about half of each spike is real and stays
	blurb = "Owns buildings. Nobody has seen the buildings.",
})

table.insert(Config.ASSETS, {
	id = "NRML", name = "Normal Industries Ltd",
	color = Color3.fromRGB(150, 190, 110),
	startPrice = 3.07,
	volatility = 0.0008, drift = 0.00003,
	newsSensitivity = 0.25,
	beta = 0.10,
	shady = 2,
	-- twice the weight, twice the size and a harder lean than BLDG. This is
	-- the one that does nothing for a minute and then moves a tenth of its
	-- value in four seconds.
	burstWeight = 11, burstMult = 28, burstUp = 0.61, burstRamp = 2.0,
	burstPermanence = 0.60,   -- most of each spike is real. That is the risk.
	blurb = "The name is the only normal thing about it.",
})

Config.SHADY = {
	--[[
		Heat per second, per open position, at FULL exposure — that is, with
		the whole Bank staked on it. Scaled linearly by margin/bank, so a
		token position barely registers and betting the firm ticks hard.

		Calibrated against HEAT_MAX = 100: holding half the Bank in NRML for
		thirty seconds is about 17 Heat, so it takes real commitment over
		several days to get anyone arrested, and a quick in-and-out is nearly
		free. The decision is how long you dare, not whether you click.
	]]
	HEAT_PER_SEC = { [1] = 0.35, [2] = 1.10 },

	-- one Heat application per second rather than per frame: the meter is
	-- broadcast on change and sixty packets a second would be absurd
	TICK = 1.0,

	-- what the market list calls them, under the honest ten
	SECTION_LABEL = "UNLISTED",
}

-- Heat has a fixed table of named sources with fixed amounts; holding a
-- shady position is a RATE, so it goes through Heat:accrue instead. Named
-- here anyway so it shows up in the contribution breakdown as words rather
-- than as an unattributed number.
Config.HEAT_SOURCES.SHADY_POSITION = 0

-- ─────────────────────────────────────────────────────────────────────
-- THE CATALOGUE  (2026-09-27 — "add more stuff")
--
-- Andrew, going to bed: *"we have a bunch of not enough friction going on
-- right now. Add some more friction to my life. I mean, that doesn't mean mess
-- up. I mean, just like add more stuff... it's Wolf of Wall Street after all.
-- Like, try to figure some fun stuff to add. Like, some LARPing stuff."*
--
-- Appended rather than written into the tables above, per the rule at the top
-- of this file. Everything here is CASH tier: DESIGN.md §10a rule 3 —
-- persistent Cash only, nothing that touches the market, the quota, Heat or
-- the Bank. If an item in this block could affect a price it is a bug.
--
-- ── WHY SLOTS ──────────────────────────────────────────────────────
-- `Save:equip` keys `profile.equipped` by the item's `kind`, one item per
-- kind, and toggles. So `kind` is a SLOT, and that is the whole friction
-- mechanism: you own everything you bought and you can only wear, place or
-- perform one thing per slot per day.
--
--   tool       what is in your hand
--   outfit     the suit
--   accessory  worn, not held
--   flair      the nameplate
--   desk       the centrepiece ON your desk            ← new
--   shelf      the shelf BEHIND you                    ← new
--   floor      the thing standing BESIDE your desk     ← new
--   stunt      your once-a-day bit                     ← new
--
-- Four new slots, so a fully kitted player is flexing eight things at once and
-- had to choose within every one of them. It also gives `EXTRA LOADOUT SLOTS`
-- (the 99 R$ pass in Config.ROBUX) something concrete to sell.
--
-- ── STUNTS ARE OWNED, NOT CONSUMED ─────────────────────────────────
-- A stunt fires once per day and you keep it forever. Deliberately not a
-- consumable: there is no bookkeeping, nobody wastes one, and the bit becomes
-- part of who you are on the floor rather than a thing you spent. `stunt` is
-- one slot, so you walk in each morning having picked today's joke.
--
-- Delivery is built (2026-09-29): Services/Stunts.luau + client/Stunts.client.luau
-- perform every stunt row; see the STUNTS — DELIVERY block further down.
-- (Corrected 2026-10-04, L2: this used to say DELIVERY IS NOT BUILT.)
-- ─────────────────────────────────────────────────────────────────────

--[[
	The copy rule for this whole block, because it is the part that will rot
	first: THE SITUATION IS THE JOKE. Never a joke about the joke, never a
	wink, never an exclamation mark. "It is not doing well. Nobody has claimed
	it" is funny because it is a true sentence about a plant. "LOL sad plant!!"
	is not. DESIGN_SYSTEM §8.
]]
local CATALOGUE = {
	-- ── FLOOR — the thing standing beside your desk ──
	{ id = "SUPERCAR", name = "The Supercar", cost = 45_000, kind = "floor",
	  desc = "Parked beside your desk, gold, about two studs long. It has never been driven. It never will be." },
	{ id = "PUTTING_GREEN", name = "The Putting Green", cost = 22_000, kind = "floor",
	  desc = "Two feet of felt and one ball. The hole is not regulation." },
	{ id = "SAFE", name = "The Floor Safe", cost = 38_000, kind = "floor",
	  desc = "Chest height, combination dial, door ajar. Empty, and ajar on purpose." },

	-- ── DESK — the centrepiece on your desk ──
	{ id = "FERN", name = "The Fern", cost = 1_000, kind = "desk",
	  desc = "It is not doing well. Nobody has claimed it." },
	{ id = "WATCH_TRAY", name = "The Watch Tray", cost = 28_000, kind = "desk",
	  desc = "Velvet, six watches. You are wearing a seventh." },
	{ id = "TROPHY", name = "The Trophy", cost = 18_000, kind = "desk",
	  desc = "WORLD'S BEST TRADER. It does not say who awarded it." },
	{ id = "GOLD_KEYBOARD", name = "The Gold Keyboard", cost = 14_000, kind = "desk",
	  desc = "Gold-plated. The keys are measurably harder to press." },
	{ id = "DESK_BULL", name = "The Desk Bull", cost = 16_000, kind = "desk",
	  desc = "A nine-inch casting of the one in the lobby. Rubbing it does nothing. Rubbing the real one also does nothing." },
	{ id = "SECOND_PHONE", name = "The Second Phone", cost = 9_000, kind = "desk",
	  desc = "Rings whenever the first one does. Cannot be answered." },

	-- ── SHELF — behind you, at head height, in everyone's eyeline ──
	{ id = "OWN_HUMIDOR", name = "Your Own Humidor", cost = 24_000, kind = "shelf",
	  desc = "The boss has one on his desk. Now the shelf behind you has one too." },
	{ id = "OWN_ICE_BUCKET", name = "The Ice Bucket", cost = 12_000, kind = "shelf",
	  desc = "Ice, a bottle, and condensation that never runs." },
	{ id = "AWARD_WALL", name = "The Award Wall", cost = 35_000, kind = "shelf",
	  desc = "Eleven framed certificates. Nine are for attendance." },
	{ id = "MODEL_YACHT", name = "The Model Yacht", cost = 30_000, kind = "shelf",
	  desc = "Scale 1:120. The brochure for the real one is propped beside it." },

	-- ── TOOL — in your hand ──
	{ id = "BIG_CHEQUE", name = "The Oversized Cheque", cost = 26_000, kind = "tool",
	  desc = "Four feet wide, made out to you for your best day's take. It updates." },
	{ id = "BRICK_PHONE", name = "The Brick Phone", cost = 11_000, kind = "tool",
	  desc = "An eighties handset with an aerial. One bar, anywhere in the building." },

	-- ── WORN ──
	{ id = "SUSPENDERS", name = "The Suspenders", cost = 7_000, kind = "accessory",
	  desc = "Red, and worn with a belt, which defeats both of them." },
	{ id = "SLICKBACK", name = "The Slickback", cost = 9_000, kind = "accessory",
	  desc = "Wet-look. Holds through a crash." },
	{ id = "NAMEPLATE_BRASS", name = "The Brass Nameplate", cost = 6_000, kind = "flair",
	  desc = "Brass, not gold. Everyone can tell from across the floor." },

	-- ── STUNT — one a day, and you only get to pick one ──
	{ id = "CONFETTI_CANNON", name = "The Confetti Cannon", cost = 20_000, kind = "stunt",
	  desc = "Fires once a day, whenever you like. Usually the wrong moment." },
	{ id = "ENTOURAGE", name = "The Entourage", cost = 50_000, kind = "stunt",
	  desc = "Three men in suits follow you for the rest of the day. They do not speak and they will not explain themselves." },
	{ id = "LOBSTER_LUNCH", name = "The Lobster Lunch", cost = 32_000, kind = "stunt",
	  desc = "A waiter finds your desk mid-session and serves you lunch. He waits for a tip." },
	{ id = "PA_ANNOUNCEMENT", name = "The PA Announcement", cost = 24_000, kind = "stunt",
	  desc = "The office PA reads out one line of your choosing. There are six lines and you wrote none of them." },
}

for _, item in ipairs(CATALOGUE) do
	table.insert(Config.COSMETICS, item)
end

--[[
	Slot metadata: the label the shop shows, and the order the sections run in.
	Held separately from the items so a new item never has to restate it, and
	so the shop does not hard-code a list of kinds it happens to know about.

	`worn` marks the slots that need a character change to be visible. None of
	them are wired yet (see docs/MONETIZATION_PROPOSAL.md §3.2 — nothing reads
	`profile.equipped` and `Save:ownsCosmetic` does not exist), so every item
	in this block is currently buyable and invisible. That is the same state
	the eight original cosmetics are already in; it is not a new gap.
]]
Config.COSMETIC_SLOTS = {
	{ kind = "tool",      label = "IN YOUR HAND",   order = 1, worn = true },
	{ kind = "outfit",    label = "THE SUIT",       order = 2, worn = true },
	{ kind = "accessory", label = "WORN",           order = 3, worn = true },
	{ kind = "flair",     label = "THE NAMEPLATE",  order = 4, worn = true },
	{ kind = "desk",      label = "ON YOUR DESK",   order = 5, worn = false },
	{ kind = "shelf",     label = "BEHIND YOU",     order = 6, worn = false },
	{ kind = "floor",     label = "BESIDE THE DESK",order = 7, worn = false },
	{ kind = "stunt",     label = "ONCE A DAY",     order = 8, worn = false },
}

function Config.slotInfo(kind: string?)
	for _, s in ipairs(Config.COSMETIC_SLOTS) do
		if s.kind == kind then return s end
	end
	return nil
end

-- ─────────────────────────────────────────────────────────────────────
-- ROBUX  (docs/MONETIZATION_PROPOSAL.md)
--
-- EVERY ID IS 0 AND THAT IS THE POINT. Same pattern as Config.PLACES.GAME:
-- the code is fully built and completely inert until Andrew creates the
-- products in the Creator Dashboard and the real ids land here. A row with
-- id = 0 renders in the shop with its price struck through and the button
-- disabled, so the page is honest about what cannot be bought yet instead of
-- prompting a purchase that would fail.
--
-- NOTHING HERE MAY TOUCH THE MARKET. Not the price, not the quota, not Heat,
-- not the Bank, not leverage, not a tip. The list of things deliberately NOT
-- sold is in the proposal §2.2 and it is written down so that nobody adds one
-- later by accident.
--
-- NO CASH BOOST. Asked for and then withdrawn by Andrew herself, twice:
-- *"I think they'd be fine if it's just, like, cash boosts. But then also that
-- kind of ruins the point of the game. So I, that's why I originally said
-- no."* The proposal's §1.3 agrees for a second reason — a multiplier on
-- CASH_OVERFLOW_RATE would sell a stake in a chance-driven payout, which is
-- the one thing in this game that is genuinely hard to defend.
--
-- NO ADMIN ABUSE. *"we can maybe add admin abuse, but that's not right now.
-- That's kind of corny."*
-- ─────────────────────────────────────────────────────────────────────
Config.ROBUX = {
	-- ── PASSES: one-time, permanent, UserOwnsGamePassAsync ──
	{ id = 0, sku = "PASS_FLOOR_BOSS", kind = "pass", price = 299,
	  name = "The Floor Boss",
	  desc = "The corner desk, gold on everything, and a nameplate you type yourself.",
	  note = "Everything in it is visible from across the floor." },

	{ id = 0, sku = "PASS_WARDROBE", kind = "pass", price = 199,
	  name = "The Wardrobe",
	  desc = "Four suits that should not be worn to work. Stacks with the Cash suits.",
	  note = "Nothing in here can be bought with Cash." },

	{ id = 0, sku = "PASS_GOLD_FLEX", kind = "pass", price = 149,
	  name = "Gold Flex Kit",
	  desc = "A gold money gun, and the notes it fires carry your face.",
	  note = "The gun itself stays buyable with Cash. This is the finish." },

	{ id = 0, sku = "PASS_CHANT", kind = "pass", price = 149,
	  name = "The Chant",
	  desc = "The chest-thump, the hum, and two more. Everyone on the floor can hear it.",
	  note = "Emotes." },

	{ id = 0, sku = "PASS_LOADOUT", kind = "pass", price = 99,
	  name = "Extra Loadout Slots",
	  desc = "Save three full loadouts and switch between them at the desk.",
	  note = "Convenience. Changes nothing you can do." },

	-- ── BUNDLE: a pass whose contents are shown as tiles (ref 02) ──
	{ id = 0, sku = "BUNDLE_SIGNING_BONUS", kind = "pass", price = 149,
	  name = "The Signing Bonus",
	  desc = "Your first day, dressed. Three Cash items, unlocked outright.",
	  note = "Cheaper than buying the three.",
	  contents = { "SUIT_NAVY", "SHADES", "FERN" } },

	-- ── PRODUCTS: repeatable, ProcessReceipt ──
	{ id = 0, sku = "PROD_SNACK", kind = "product", price = 25,
	  name = "A Snack From The Machine",
	  desc = "Six labelled buttons. You get the one you pressed. You can hold it and eat it.",
	  note = "It does nothing." },

	{ id = 0, sku = "PROD_ROUND", kind = "product", price = 75,
	  name = "A Round For The Floor",
	  desc = "Everyone on the floor gets a bottle, and the banner says who bought it.",
	  note = "Mechanically nothing. That is the whole product." },
}

--[[
	Robux never rolls a die. Rule 4 of DESIGN.md §10a and the single hardest
	line in the compliance frame: a "mystery" button is a paid random item and
	that is the highest-risk category there is. Every row above states exactly
	what it gives BEFORE the button is pressed, and this assert is here so a
	future row cannot quietly stop doing that.
]]
for _, r in ipairs(Config.ROBUX) do
	assert(r.desc and #r.desc > 0, ("Config.ROBUX %s has no description — a Robux item MUST state what it gives before purchase"):format(tostring(r.sku)))
	assert(r.kind == "pass" or r.kind == "product", ("Config.ROBUX %s has an unknown kind"):format(tostring(r.sku)))
end

function Config.robuxBySku(sku: string?)
	for _, r in ipairs(Config.ROBUX) do
		if r.sku == sku then return r end
	end
	return nil
end

-- True while no real ids exist. The shop reads this to decide whether to show
-- the Robux sections at all, so the day the ids land the page changes by
-- itself and nothing else has to be edited.
function Config.robuxLive(): boolean
	for _, r in ipairs(Config.ROBUX) do
		if (tonumber(r.id) or 0) > 0 then return true end
	end
	return false
end

-- ─────────────────────────────────────────────────────────────────────
-- CODES
--
-- Taken from reference/shop_format/03 — a feature this game did not have.
-- A code pays persistent CASH and nothing else: DESIGN.md §10a rule 3 still
-- holds, so a code can never touch the Bank, the quota, Heat or the market.
-- One redemption per account, tracked in `profile.redeemed`.
--
-- Deliberately NOT a random reward. Rule 4 — nothing in this game rolls a die
-- for a reward, and a code is exactly where that rule gets broken first.
--
-- Codes are PUBLIC the moment one person has them, so nothing here is worth
-- more than a couple of surviving days. The fern is 1,000 on purpose: the
-- cheapest possible thing to own is the most fun thing to give away.
-- ─────────────────────────────────────────────────────────────────────
Config.CODES = {
	STONKSTREET     = { cash = 5_000, note = "Thanks for turning up." },
	BACKEDBYNOTHING = { cash = 2_500, note = "It says so on the money." },
	SELLMETHISPEN   = { cash = 3_000, note = "You did not sell anybody a pen." },
	QUOTA           = { cash = 1_000, note = "This does not count toward it." },
	FERN            = { cash = 1_000, note = "Exactly enough for the fern." },
}

-- Codes are matched case- and space-insensitively, because nobody types a
-- code the way it was written down.
function Config.normaliseCode(raw: any): string
	if typeof(raw) ~= "string" then return "" end
	return (raw:upper():gsub("[^A-Z0-9]", ""))
end

-- ─────────────────────────────────────────────────────────────────────
-- WHICH SHOP ITEMS ACTUALLY DO SOMETHING
--
-- `Config.SHOP_ITEMS` has twelve rows and SIX of them are consumed by
-- nothing. Verified by grep, not by reading the descriptions:
--
--   INSIDER_TIP  live — Shop:_useInsiderTip
--   PUMP_KIT     live — Shop EFFECTS -> _useManipulation
--   SPOOF_BOT    live — same
--   BOILER_ROOM  live — same
--   BRIBE        live — heatRelief, applied in Shop:purchase
--   OFFSHORE     live — Heat.luau:244, shelters a fraction on seizure
--   EXTRA_SLOT      DEAD
--   FAST_EXEC       DEAD
--   INDICATORS      DEAD
--   SECOND_MONITOR  DEAD
--   COFFEE          DEAD
--   BIG_STEPS       DEAD
--
-- So the six shady items work and every clean item is a no-op. The desk shop
-- spends the SHARED bank — the same pool the quota is measured against — so
-- selling a 22,000 no-op out of it is not a cosmetic bug, it is taking the
-- party's money for nothing.
--
-- Until they are wired they are shown and LOCKED, with the reason on the
-- card. Shown rather than hidden because the clean column existing is the
-- design (DESIGN.md §7), and because hiding them is how they get forgotten.
--
-- Flip a row to true the moment its consumer lands. The guard in
-- Shop:purchase reads this table, so the lock is not merely cosmetic.
-- Disposition for each of the six: docs/MONETIZATION_PROPOSAL.md §3.1.
-- ─────────────────────────────────────────────────────────────────────
Config.SHOP_ITEM_LIVE = {
	INSIDER_TIP = true,
	PUMP_KIT = true,
	SPOOF_BOT = true,
	BOILER_ROOM = true,
	BRIBE = true,
	OFFSHORE = true,

	EXTRA_SLOT = false,
	FAST_EXEC = false,
	INDICATORS = false,
	SECOND_MONITOR = false,
	COFFEE = false,
	BIG_STEPS = false,
}

-- Unknown ids default to LIVE: a new item should work the moment it is added,
-- and someone adding one must not have to discover this table to make it
-- buyable. Only an explicit `false` locks a row.
function Config.shopItemLive(id: any): boolean
	if typeof(id) ~= "string" then return false end
	return Config.SHOP_ITEM_LIVE[id] ~= false
end

-- ─────────────────────────────────────────────────────────────────────
-- COSMETIC OWNERSHIP
--
-- FALSE is Andrew's call, 2026-09-27: build the wearing system and the
-- purchase plumbing, but leave ownership unenforced until real gamepasses
-- exist. Nothing a playtester can reach gets worse and the switch is one
-- line.
--
-- What changes when this goes true, so it is not a surprise (the full table
-- is in docs/MONETIZATION_PROPOSAL.md §4): the money gun, the cigar and the
-- champagne stop being in everybody's backpack and become 25,000 / 5,000 /
-- 9,000 of persistent Cash. The proposal recommends the CIGAR stays free
-- regardless — it is the celebration beat after a met quota and gating it
-- makes an early day emptier for 5,000.
--
-- Worn and desk cosmetics are NOT affected by this flag. Those come from
-- `profile.equipped`, and you can only equip what you bought, so ownership
-- is already enforced there by construction.
-- ─────────────────────────────────────────────────────────────────────
Config.ENFORCE_COSMETIC_OWNERSHIP = false

-- ═════════════════════════════════════════════════════════════════════
-- THE COLOUR BUDGET
--
-- Cosmetic events used to live in FORTUNE_EVENTS with a `kind` the dispatcher
-- does not recognise. That put them in the BLESSING POOL, where every one of
-- them could fire instead of a real blessing. With one row (the interns) that
-- was a 17% dilution. With the comedy slate below it would have been 60% — six
-- times in ten a blessing lands as nothing, the game feels stingier, and no
-- single change explains why.
--
-- So colour is paid for out of its own pot: its own clock, its own gap, its own
-- telegraph, and it never touches Fortune's `sinceLast`. Fortune and comedy can
-- now be tuned independently, which is the only way either dial is usable.
--
-- Deliberately more frequent and shorter-fused than Fortune. These cost the
-- player nothing, so they can afford to be common — that is the whole point of
-- giving them a separate budget.
-- ═════════════════════════════════════════════════════════════════════
Config.COLOUR = {
	PER_DAY     = 2.4,   -- expected colour events in a 300s day
	MIN_GAP     = 16,    -- seconds between two of them
	QUIET_START = 10,    -- shorter than Fortune's: the office can be silly early
	QUIET_END   = 12,
	TELEGRAPH   = 2.5,   -- a shorter fuse. Dread is not the point here.
}

--[[
	Every row here is cosmetic. `kind = "cosmetic"` is not recognised by
	Fortune:_land, so it falls straight through to the announcement and touches
	no Bank, Heat, Trade or price. Anything with a mechanical effect belongs in
	FORTUNE_EVENTS instead, on Fortune's budget, where it can be gated by tier.

	`once = true` means at most once per day, for the callbacks — HE'S BACK
	should not be able to become the whole day's comedy on a bad roll.

	All tier 0 by definition: they cannot hurt you, so they are never gated and
	they can all fire on day one. A day one with nothing in it is not a gentle
	day, it is a dead one.
]]
Config.COLOUR_EVENTS = {
	-- ── the swarm. Moved here out of FORTUNE_EVENTS, which is the whole
	-- reason this table exists: it was the first cosmetic row and it was
	-- sitting in the blessing pool taking a real blessing's place.
	{ id = "INTERN_SWARM", kind = "cosmetic", label = "THE INTERNS",
		telegraph = "SOMETHING IS HAPPENING IN THE STAIRWELL",
		headline = "THE INTERNS ARE LOOSE ON THE FLOOR",
		blurb = "Nobody knows who let them out. Nobody is going to admit it." },

	{ id = "CHAIR_THIEF", kind = "cosmetic", label = "THE CHAIR",
		telegraph = "SOMEBODY IS LOOKING FOR SOMEWHERE TO SIT",
		headline = "THERE IS AN INTERN IN YOUR CHAIR",
		blurb = "It has made eye contact. It is not going anywhere." },

	{ id = "CHIMP", kind = "cosmetic", label = "THE CHIMP",
		telegraph = "SOMETHING IS COMING DOWN THE CORRIDOR",
		headline = "THERE IS A CHIMPANZEE ON ROLLERBLADES",
		-- The blurb NEVER explains it. That is the entire event.
		blurb = "It did not stop." },

	{ id = "CHIMP_BACK", kind = "cosmetic", label = "THE CHIMP", once = true,
		telegraph = "SOMETHING IS COMING BACK DOWN THE CORRIDOR",
		headline = "IT IS WEARING A TIE NOW",
		blurb = "Nobody is commenting on the tie either." },

	{ id = "POOL_PARTY", kind = "cosmetic", label = "THE POOL PARTY",
		telegraph = "A DELIVERY HAS ARRIVED FOR THE FIFTH FLOOR",
		headline = "THE FLOOR HAS BEEN REDECORATED",
		blurb = "Trading continues. Nobody has acknowledged the flamingo." },

	{ id = "GOLDFISH", kind = "cosmetic", label = "THE GOLDFISH",
		telegraph = "SOMEBODY HAS PUT SOMETHING ON A DESK",
		headline = "THE BOWL IS EMPTY",
		blurb = "It was a warning to the others." },

	{ id = "BULL_DRESSED", kind = "cosmetic", label = "THE BULL",
		telegraph = "SOMEBODY IS STANDING BY THE STATUE",
		headline = "THE BULL IS WEARING SUNGLASSES",
		-- no explanation, ever, in any copy
		blurb = "No further information is available." },

	{ id = "WET_FLOOR", kind = "cosmetic", label = "THE WET FLOOR",
		telegraph = "MAINTENANCE IS ON THE FLOOR",
		headline = "THE FLOOR HAS JUST BEEN MOPPED",
		blurb = "The sign is out. It does not help." },

	{ id = "TROUSERS", kind = "cosmetic", label = "TROUSERS",
		telegraph = "SOMETHING IS WRONG WITH SOMEBODY",
		headline = "SOMEBODY HAS LOST THEIR TROUSERS",
		blurb = "It has not been mentioned. It will not be mentioned." },

	{ id = "LIGHTS_OUT", kind = "cosmetic", label = "THE LIGHTS", duration = 8,
		telegraph = "THE BUILDING IS DOING SOMETHING WITH THE POWER",
		headline = "THE LIGHTS HAVE GONE OUT",
		blurb = "The terminals still work. You just cannot see the room." },
}

for _, e in ipairs(Config.COLOUR_EVENTS) do
	Config.EVENT_TIERS[e.id] = 0
end

--[[
	THE INTERNS used to be appended to FORTUNE_EVENTS here. It has moved into
	COLOUR_EVENTS above. Strip it out of the blessing pool rather than leaving a
	duplicate: two rows with the same id would both be rollable, and the one in
	FORTUNE_EVENTS would go on doing the exact damage the colour budget exists
	to stop.
]]
for i = #Config.FORTUNE_EVENTS, 1, -1 do
	if Config.FORTUNE_EVENTS[i].id == "INTERN_SWARM" then
		table.remove(Config.FORTUNE_EVENTS, i)
	end
end

-- ═════════════════════════════════════════════════════════════════════
-- EVENTS THAT DO SOMETHING — these stay on Fortune's budget, where the
-- day ramp can gate them.
-- ═════════════════════════════════════════════════════════════════════

--[[
	THE WIRE. A courier crosses the floor with cash taped under a coat.

	`kind = "wire"` is a new effect because this event has two outcomes and the
	choice between them is not Fortune's to make — it depends on whether the SEC
	agent happens to be on the floor at that moment. Fortune asks, through a
	hook Main wires to SetPieces, and pays out accordingly:

	  got through   +amount to the bank, and SOME heat
	  caught        -amount * CAUGHT_MULT, and a lot more heat

	It adds Heat either way, on Andrew's note (2026-09-27) and because it
	closes a hole: smuggling cash through your own office for a payout with no
	downside was the one event in the slate that was pure upside for crime.
]]
table.insert(Config.FORTUNE_EVENTS, {
	id = "WIRE", good = true, kind = "wire", amount = 0.07,
	label = "THE WIRE",
	telegraph = "SOMEBODY IS CROSSING THE FLOOR IN A COAT THAT DOES NOT FIT",
	headline = "THE WIRE CAME THROUGH",
	blurb = "Nobody asked where it came from. Nobody is going to.",
	caughtHeadline = "SHE WAS STOPPED AT THE LIFT",
	caughtBlurb = "The agent was already on the floor. Somebody should have checked.",
})
Config.EVENT_TIERS.WIRE = 0

--[[
	Heat keys must be REAL keys from Config.HEAT_SOURCES. Heat:add warns and
	returns for anything it does not know, so a typo here is a silent no-op —
	the event fires, the banner appears, and no Heat is ever added. Both of
	these were wrong on the first pass ("OFFSHORE", "BRIBE").
]]
Config.WIRE = {
	CAUGHT_MULT = 2.0,                     -- costs double what it would have paid
	HEAT_OK     = "OFFSHORE_MOVE",         -- 12
	HEAT_CAUGHT = "BRIBE_REGULATOR",       -- 18
}

-- Nobody went for the coffee. A small, petty heat source of its own, so the
-- banner can honestly say what it was for.
Config.HEAT_SOURCES.COFFEE_SPITE = 5

--[[
	SELL ME THIS PEN. A pen appears on every desk with a prompt; the first
	player to use it takes the credit and everyone else is told they were too
	slow. The money is awarded by Interactables when the prompt fires, not here
	— this row only starts it, so the kind is cosmetic even though the event
	very much gives you something.
]]
table.insert(Config.FORTUNE_EVENTS, {
	id = "PEN_PITCH", good = true, kind = "cosmetic", duration = 20,
	label = "SELL ME THIS PEN",
	telegraph = "SOMEBODY IS HANDING OUT PENS",
	headline = "SELL ME THIS PEN",
	blurb = "First one to close it takes the commission.",
})
Config.EVENT_TIERS.PEN_PITCH = 0

--[[
	THE COFFEE RUN. Somebody has to go. Whoever takes the prompt is locked out
	of trading for a while and gets NOTHING; everyone else gets the bonus. If
	nobody goes, the whole floor takes Heat for being ungrateful.

	Cosmetic here for the same reason as the pen: Interactables owns the payout,
	because the payout depends on who pressed the button.
]]
table.insert(Config.FORTUNE_EVENTS, {
	id = "COFFEE_RUN", good = true, kind = "cosmetic", duration = 30,
	label = "THE COFFEE RUN",
	telegraph = "SOMEBODY HAS SAID THEY ARE GOING",
	headline = "SOMEBODY HAS TO GO",
	blurb = "Whoever goes gets nothing. That is the deal.",
})
Config.EVENT_TIERS.COFFEE_RUN = 1

Config.COFFEE = {
	AWAY      = 15,    -- seconds the volunteer cannot trade
	BONUS     = 0.05,  -- fraction of quota, to EVERYONE ELSE
	SPITE     = "COFFEE_SPITE",  -- HEAT_SOURCES key if nobody goes
}

-- FORTY PIZZAS. Nobody ordered them. The bank is charged.
table.insert(Config.FORTUNE_EVENTS, {
	id = "PIZZAS", good = false, kind = "bank", amount = -0.045,
	label = "FORTY PIZZAS",
	telegraph = "THERE IS A DELIVERY DRIVER AT RECEPTION",
	headline = "FORTY PIZZAS HAVE ARRIVED",
	blurb = "The order was placed from this floor.",
})
Config.EVENT_TIERS.PIZZAS = 1

--[[
	THE MONEY GUN GOES OFF BY ITSELF, and it is spraying the shared bank.

	`kind = "drain"` is a new effect: `amount` is a fraction of today's quota
	charged EVERY SECOND for `duration`, and it stops early the moment a player
	picks the gun up. A one-off charge would not work — the joke is the meter
	running while four people decide whose job it is to get up.
]]
table.insert(Config.FORTUNE_EVENTS, {
	id = "MONEY_GUN_LOOSE", good = false, kind = "drain",
	amount = 0.006, duration = 12,
	label = "THE MONEY GUN",
	telegraph = "SOMETHING IS SPINNING UP ON THE FLOOR",
	headline = "THE MONEY GUN IS FIRING BY ITSELF",
	blurb = "That is the firm's money. Somebody go and get it.",
})
Config.EVENT_TIERS.MONEY_GUN_LOOSE = 1

--[[
	THE BATHROOM SITUATION. A cone, a hand-written sign, and a plumber's bill.

	The second beat is the one that lands: `accuse` seconds after it arrives,
	a follow-up banner names a random player. No evidence. No appeal.

	NOTE, for whoever picks this up: the version in docs/HANDOFF_EVENTS.md
	§8c.1 also shuts the bathroom, which would take the TOILET NEWSPAPER — one
	of the three surfaces News posts to — off the floor for the rest of the day.
	That is the better event and it is NOT built here, because it needs News to
	grow a way to disable a surface. This row is the sign, the bill and the
	accusation only.
]]
table.insert(Config.FORTUNE_EVENTS, {
	id = "BATHROOM", good = false, kind = "bank", amount = -0.02,
	label = "THE BATHROOM",
	telegraph = "SOMEBODY HAS COME OUT OF THE BATHROOM VERY QUICKLY",
	headline = "THE BATHROOM IS OUT OF ORDER",
	blurb = "A plumber has been called. He is not pleased.",
	accuse = 14,
})
Config.EVENT_TIERS.BATHROOM = 1

-- ── set-piece tuning for the new scenes ────────────────────────────
Config.SET_PIECES.POOL = { SECONDS = 30 }
Config.SET_PIECES.CHIMP = { SPEED = 26 }   -- it is on wheels; it does not walk
Config.SET_PIECES.GOLDFISH = { SECONDS = 26, EAT_AFTER = 2 }
Config.SET_PIECES.BULL = { SECONDS = 0 }   -- 0 = stays until the bell
Config.SET_PIECES.CHAIR = { SECONDS = 25 }

--[[
	THE BATHROOM, finished (2026-09-29). The row now shuts the TOILET NEWSPAPER
	for the rest of the day. `shuts` names a News surface; Fortune hands it to
	News through the handler Main wires, and News reopens it at the next PREP by
	itself. Set by key on the existing row rather than edited in place — which
	also makes the row's own NOTE ("it is NOT built here") out of date.
]]
for _, e in ipairs(Config.FORTUNE_EVENTS) do
	if e.id == "BATHROOM" then
		e.shuts = "NEWSPAPER"
	end
end

--[[
	THE ENDINGS (2026-09-29). Two endings, three renderings, still one
	`survived` flag between the two code paths. Round:_ending reads this
	table and sends the answer as `ending` on the terminal phase packet and
	in the RunSummary; Alerts draws whichever card that names.

	FBI_BOAT_HEAT — a COLLAPSE with Heat at or above this at the moment of
	collapse gets the boat (docs/HANDOFF_EVENTS.md §6.12). Deliberately
	below the HUD's red band (0.75 of HEAT_MAX): Heat resets to zero the
	moment it reaches ARREST_THRESHOLD, so "high when the firm went under"
	can only mean 60-99. A line at 75 would leave a window the boat almost
	never fits through. Round falls back to 60 if this table is absent.

	LEAVING_DO — false puts CASHOUT back on the plain YOU GOT OUT card
	(§8b.12). The card half is built; the scene half is not.
]]
Config.ENDINGS = {
	FBI_BOAT_HEAT = 60,
	LEAVING_DO = true,
}

--[[
	SELL ME THIS PEN — the commission (2026-09-29, Interactables section 10).

	CREDIT is a fraction of TODAY'S quota, credited once to whoever sells the
	pen first and attributed to them in the Bank ledger. Rounded down to $100
	like every Fortune amount.

	0.06 sits between THE COFFEE RUN's 0.05, which somebody pays for with 15s
	off the terminal, and CLIENT_TIP's 0.08, which costs nobody anything. The
	pen asks for a reflex, not a sacrifice, and in any party with its eyes
	open it is close to a guaranteed payout, so it stays under the free one.
	Day 1 Broker quota is $90k, so the pen is worth $5,400 there.
]]
Config.PEN = {
	CREDIT = 0.06,
}

--[[
	TWO PLACES (2026-09-29). The GAME place exists: 131847111382039, same
	experience (GameId 10768166472), same group owner, an identical copy of
	the MENU place including ServerStorage. Setting this is what switches
	START from the local fallback to reserve-and-teleport
	(PlaceRole.canTeleport) — in live servers only; Studio can never teleport
	and still runs every START locally, through the same code path.

	STUDIO_ROLE "AUTO": in Studio, a place that is one of the two published
	PlaceIds takes that role, so opening the Floor place in Studio drops you
	on the floor and opening Broke Street gives you the menu. Anything else
	(an unpublished copy, a local file) falls back to MENU as before. Set
	"MENU" or "GAME" here to force one.
]]
Config.PLACES.GAME = 131847111382039
Config.STUDIO_ROLE = "AUTO"

-- Matchmaking across the two places. See Party.luau.
Config.PARTY.TICKET_MAP     = "BrokeStreetLaunch_v1" -- MemoryStore: the launch ticket, keyed by PrivateServerId
Config.PARTY.TICKET_TTL     = 900   -- seconds; long enough for the slowest teleport
Config.PARTY.ARRIVAL_WAIT   = 25    -- GAME: seconds a player may sit with no ticket before being sent to the menu
Config.PARTY.RETURN_HOLD    = 4     -- GAME: seconds after the run ends before everyone goes back to the menu
Config.PARTY.TELEPORT_TRIES = 3     -- attempts per player before a teleport is given up on

--[[
	THE DEV PANEL (2026-09-29, Services/DevPanel.luau + client/DevPanel.client.luau).

	Who may open it. Checked SERVER-SIDE on every single request; the client
	only ever asks. In Studio everyone is a dev (it is your own machine). In a
	live server it is these user ids, or anyone at or above MIN_RANK in the
	owning group, and only while LIVE is true.

	Any run the panel touches is DEV-TAINTED (Round:markDevTainted): it pays
	no Cash, writes no history and never reaches a leaderboard. Save's
	destructive helpers (devReset, devDropRuns) stay Studio-only regardless.
]]
Config.DEV = {
	USER_IDS = { 0 },            -- the owner's UserId (set before publishing)
	GROUP_ID = 0,                -- the group that owns both places (set before publishing)
	MIN_RANK = 254,              -- 255 is the owner; 254 the rank below
	LIVE = true,                 -- false: the panel exists in Studio only
	KEY = "F2",                  -- Enum.KeyCode name that toggles it
	-- Studio playtests write to the REAL DataStore. By default every Studio
	-- run is dev-tainted and pays nothing; true only to test Cash payouts
	-- (and then clean up with Save:devDropRuns).
	STUDIO_RUNS_COUNT = false,
}


--[[
	STUNTS — DELIVERY (2026-09-29). Services/Stunts.luau + client/Stunts.client.luau.

	The four `kind = "stunt"` rows above were sold, equipped and did nothing.
	They now fire once per TRADING phase per player, whenever the player
	presses the key (or taps the chip), and are torn down on the bell. The
	server validates everything; the client only asks.

	THE TIP is the one place a stunt-slot item touches the Bank, and it only
	ever DEBITS: a fixed share of today's quota, pressed voluntarily by a
	person (anybody, not only the luncher), attributed in the Bank log to
	whoever pressed it. DESIGN.md §10a rules 1, 3 and 5 hold (Bank never
	credited, no market effect, no purchased advantage). The strict reading
	of this block's header — "nothing that touches the Bank" — is one switch:
	TIP_FRACTION = 0 and TIP_MIN = 0 removes the prompt and he stands there
	until the bell.

	The copy rule still applies: the situation is the joke. The PA lines are
	read ON BEHALF OF the player; the player chose one and wrote none.
]]
Config.STUNTS = {
	KEY = "G",   -- Enum.KeyCode name. Taken in src/client: E, R, P, Escape.

	CONFETTI = {
		BURST = 0.35,      -- seconds the four emitters run
		RATE = 260,        -- particles per second, across all four colours
		LIFETIME = 4.4,    -- longest a strip stays up; the host is removed after BURST + this + 1
		HEIGHT = 2.6,      -- studs above HumanoidRootPart: just over the head
		SPEED_MIN = 18,
		SPEED_MAX = 28,
		TEXTURE = "",      -- "" keeps the engine default particle; set an uploaded strip here
	},

	ENTOURAGE = {
		COUNT = 3,         -- the desc says three
		FIRST = 4.5,       -- studs of YOUR PATH between you and the first man
		SPACING = 3.2,     -- studs of path between each of them
		MAX_SPEED = 22,    -- faster than a player (16), so they never lose you
		SNAP = 24,         -- further than this from their spot and they are simply there
		MIN_GAP = 2.6,     -- they never step closer to you than this
	},

	LOBSTER = {
		WALK_SPEED = 8,        -- the SEC agent's pace; he is carrying a lobster
		STAND_BEHIND = 2.8,    -- studs behind the chair he waits at
		STAND_SIDE = 1.2,      -- and this far to one side
		TIP_FRACTION = 0.004,  -- of today's quota: ~$360 on day 1 Broker, ~$3,450 on day 7
		TIP_MIN = 250,
		TIP_ROUND = 50,
	},

	PA = {
		HOLD = 7,   -- seconds the banner stays up
		-- Six lines. The player picks one by NUMBER; the server looks the
		-- words up here, so no client can put its own text on the floor.
		LINES = {
			"I would like everyone to know that I am having an excellent day.",
			"I am not leaving. I am not leaving until I have made it all back.",
			"Whoever has been using my mug: I know, and I have told HR.",
			"The four o'clock meeting has been moved to never. I will not be taking questions.",
			"Would the owner of the silver sedan in the car park please return to it. It is rolling.",
			"Please stop asking about the bank balance. The bank balance is fine.",
		},
	},
}


--[[
	THE PA LINES, rewritten 2026-09-29. The owner: "maybe make the PA just
	say stupid stuff." Six things nobody needed to hear over a tannoy on a
	trading floor. Deadpan, no exclamation marks, nothing about anybody
	real. The player still only picks a NUMBER; the words live here.
]]
Config.STUNTS.PA.LINES = {
	"Would whoever is microwaving fish please stop. You know who you are. We all know who you are.",
	"I was asked to make an announcement. This is the announcement. I did not prepare anything else.",
	"The chair in the corner is not broken. It has always been like that. Please stop reporting the chair.",
	"Lost: one shoe, left foot. If found, please do not return it. I have made my peace with it.",
	"Reminder that the plant by the lift is plastic. Please stop watering it. It is not getting better.",
	"This is a test of the office PA. Had this been a real announcement, it would have been worse.",
}

-- SELL ME THIS PEN is a pitchman now (Interactables section 10,
-- 2026-09-29). The copy stops promising pens: the telegraph says who is
-- coming, the blurb says what to do when he gets here.
for _, e in ipairs(Config.FORTUNE_EVENTS) do
	if e.id == "PEN_PITCH" then
		e.telegraph = "A MAN WITH A PEN IS IN THE LIFT"
		e.blurb = "First one to sell it to him takes the commission."
	end
end

--[[
	THE HEAT LADDER (2026-09-29). Owner: "cops should start patrolling after
	about 25 Heat, with higher and higher levels as you go up — so people know
	the consequences of their actions. Random arrest risk after 90."

	Read by Heat.luau (the rungs, the hysteresis, the DANGER hazard, the
	pacing) and shown by HUDPanel's Heat card; the officers themselves are
	ArrestStaging's. Every key has a default in Heat.luau, so deleting this
	block brings back the same ladder with NOTICE_MULT = 1 (no pacing boost).

	TIERS        `at` is where the rung starts; `officers` walk the floor while
	             the market is open; `note` is the HUD line (<= 24 capitals so
	             it stays over 14 px on the 264-px card).
	HYSTERESIS   you fall off a rung only this far below it (no flicker at 24/26).
	DANGER       per-second hazard lambda(h) = FROM_rate * (TO_rate/FROM_rate) ^
	             ((h - FROM) / (ARREST_THRESHOLD - FROM)); mean time to a random
	             arrest sitting at 90 / 95 / 99 = 120 s / 25 s / 7 s. Heat.luau's
	             Heat.hazard header has the whole table and the reasoning.
	NOTICE_MULT  shady-ticker accrual counts this many times over until the
	             meter reaches the first rung, and at the normal rate after it:
	             the officer turns up sooner, the arrest is as far away as it
	             always was. Named sources (shop, phone, SEC) are never boosted.
	             2.0 halves time-to-WATCHED (NRML at 10% of the firm: 227 s ->
	             114 s) and moves half-the-firm-in-NRML's arrest from 182 s to
	             159 s. 1.0 turns it off.
	GATES        the longest each arrest beat waits for the room (patrol closing
	             in / officer at the victim / victim walked into the lift).
]]
Config.HEAT_LADDER = {
	HYSTERESIS = 5,
	TIERS = {
		{ at = 25, id = "WATCHED",      label = "WATCHED",      officers = 1, note = "AN OFFICER ON THE FLOOR" },
		{ at = 50, id = "INVESTIGATED", label = "INVESTIGATED", officers = 2, note = "THEY ARE WATCHING A DESK" },
		{ at = 75, id = "SURROUNDED",   label = "SURROUNDED",   officers = 3, note = "SOMEBODY IS ON THE LIFT" },
		{ at = 90, id = "DANGER",       label = "DANGER",       officers = 3, note = "IT COULD BE ANY SECOND" },
	},
	DANGER = { FROM = 90, HAZARD_FROM = 1 / 120, HAZARD_TO = 1 / 5, TICK = 1 },
	NOTICE_MULT = 2.0,
	GATES = { ding = 4, cuff = 15, jail = 20 },
}

--[[
	THE COLOUR SCENES, REWORKED (2026-09-29, the owner's review; SetPieces).

	The chimp ROAMS the floor for ROAM_SECONDS instead of crossing it in two
	seconds, knocks things over with the interns' machinery and drops banana
	peels that stay until the bell. The pool party FLOODS the floor out of the
	bathroom doorway (GROW seconds to spread). Gerald the goldfish is SCALE
	times bigger, sits there APPEAR_FOR seconds, and is carried out by an
	intern. Four new colour rows, all cosmetic, all tier 0, all torn down on
	the bell: the chimp band (the marching-band props, on chimps), an intern
	who sits on the bull until the bell, a sprinkler over one desk, and low
	gravity (client-side, restored from the saved value).
]]
Config.SET_PIECES.CHIMP.ROAM_SECONDS = 25   -- how long it roams before gliding back into the lift
Config.SET_PIECES.CHIMP.ROAM_SPEED = 12     -- studs/s; a player walks 16
Config.SET_PIECES.CHIMP.PEELS = 4           -- banana peels per visit; they stay until the bell
Config.SET_PIECES.POOL.GROW = 4             -- seconds for the water to spread out of the bathroom
Config.SET_PIECES.GOLDFISH.SCALE = 1.8      -- 1.28 studs across was too small to see from a desk
Config.SET_PIECES.GOLDFISH.APPEAR_FOR = 7   -- seconds Gerald sits there before the intern comes
Config.SET_PIECES.GOLDFISH.WALK_SPEED = 14
Config.SET_PIECES.GOLDFISH.CARRY_SPEED = 9  -- slower on the way out: he is carrying Gerald
Config.SET_PIECES.BAND = { SECONDS = 20, SPACING = 5, COUNT = 4, SPEED = 7 }
Config.SET_PIECES.SPRINKLER = { SECONDS = 15 }
Config.SET_PIECES.LOW_GRAVITY = { SECONDS = 14, FACTOR = 0.3 }

table.insert(Config.COLOUR_EVENTS, { id = "CHIMP_BAND", kind = "cosmetic", label = "THE BAND", once = true,
	telegraph = "SOMETHING IS COMING UP IN THE LIFT",
	headline = "THE CHIMPANZEES HAVE FORMED A BAND",
	blurb = "Nobody booked them. They are not stopping." })
table.insert(Config.COLOUR_EVENTS, { id = "BULL_SITTER", kind = "cosmetic", label = "THE BULL", once = true,
	telegraph = "AN INTERN HAS BEEN SEEN NEAR THE STATUE",
	headline = "THERE IS AN INTERN SITTING ON THE BULL",
	blurb = "He has been asked to get down. He has declined." })
table.insert(Config.COLOUR_EVENTS, { id = "SPRINKLER", kind = "cosmetic", label = "THE SPRINKLER",
	telegraph = "SOMETHING IS HAPPENING IN THE CEILING",
	headline = "THE SPRINKLER HAS COME ON OVER ONE DESK",
	blurb = "Only that desk. The building has no comment." })
table.insert(Config.COLOUR_EVENTS, { id = "LOW_GRAVITY", kind = "cosmetic", label = "THE BUILDING",
	telegraph = "THE BUILDING IS MAKING A NOISE IT DOES NOT USUALLY MAKE",
	headline = "THE BUILDING HAS LOST SOME OF ITS GRAVITY",
	blurb = "Facilities are aware. Please keep your feet on the floor." })
-- appended after the loop that tiers the colour rows, so tier them here
-- (an untiered row is treated as MAJOR — HANDOFF_EVENTS_2 §7)
for _, id in ipairs({ "CHIMP_BAND", "BULL_SITTER", "SPRINKLER", "LOW_GRAVITY" }) do
	Config.EVENT_TIERS[id] = 0
end

-- copy that no longer matches its scene, set by key rather than edited in place
for _, e in ipairs(Config.COLOUR_EVENTS) do
	if e.id == "GOLDFISH" then
		-- the land banner now introduces him; SetPieces says GERALD HAS BEEN LET GO. later
		e.headline = "THE OFFICE HAS A GOLDFISH. HIS NAME IS GERALD."
		e.blurb = "He is employee of the month."
	elseif e.id == "POOL_PARTY" then
		e.telegraph = "THERE IS A NOISE COMING FROM THE BATHROOM"
		e.headline = "THE FLOOR IS UNDER WATER"
		e.blurb = "Somebody has brought a flamingo. Trading continues."
	end
end

--[[
	THE CAST'S LOOK (NpcFactory, 2026-09-29). Catalog ids the owner supplied,
	verified in Studio (scratchpad catalog_map.md). HEADS are the dynamic
	HEAD asset ids, not bundle ids. ITEMS types are Enum.AccessoryType names;
	Shirt/Pants/Jacket/Shorts/DressSkirt are layered (R15 only). Hair and skin
	are picked INDEPENDENTLY per rig; never tie either to a role or outfit.
	ALLOW_BRANDED = false drops the iced amex chain (a real brand) from the
	hype men.
]]
Config.NPC_LOOK = {
	HEADS = {
		intern_a = 118322809032056,   -- "Silly Face"
		intern_b = 103203186229518,   -- "Hopeful (Cheeks)"
		intern_c = 83730807344511,    -- "Smiling Tooth Buck"
		serious  = 72457329282324,    -- "Shedletsky's Slightly Annoyed"
		annoyed  = 135299624924848,   -- "Slightly Annoyed Face"
		ugly     = 104082181136709,   -- "Manliest Meme Face (Recolorable)"
		goblin   = 83988657800478,    -- "Goofy Guy"
		meme     = 14641417577,       -- bundle 4340
	},
	GOBLIN_BODY = {
		Torso = 118913483275755, LeftArm = 120570802002564, RightArm = 114402150001422,
		LeftLeg = 140083807662397, RightLeg = 103004759723328,
	},
	ITEMS = {
		heart_boxers       = { id = 86889724419514, type = "Shorts" },
		poop_undies        = { id = 110776939170691, type = "Pants" },
		fedora             = { id = 127183560491183, type = "Hat" },
		pinstripe_bodysuit = { id = 12847660432, type = "Jacket" },
		gray_coat          = { id = 8516648620, type = "Jacket" },
		gray_pants         = { id = 107959573733395, type = "Pants" },
		nerd_glasses       = { id = 9186842626, type = "Face" },
		bodyguard_glasses  = { id = 13395221180, type = "Face" },
		unicorn_centaur    = { id = 9559105009, type = "Pants" },
		big_feet           = { id = 12868498984, type = "Pants" },
		baggy_pants        = { id = 90275420952638, type = "Pants" },
		iced_chain         = { id = 5270699726, type = "Neck" },
		amex_chain         = { id = 131531918811055, type = "Neck", branded = true },
		lion_chain         = { id = 17046226633, type = "Neck" },
		goat_chain         = { id = 73595395146543, type = "Neck" },
		money_chain        = { id = 15237969727, type = "Neck" },
		pink_track_pants   = { id = 104723699407414, type = "Pants" },
		leopard_track_top  = { id = 87080820900824, type = "Jacket" },
		nightlife_dress    = { id = 128457765521307, type = "DressSkirt" },
		brunette           = { id = 15615476915, type = "Hair" },
		blond              = { id = 17209489998, type = "Hair" },
		dreads             = { id = 123157352376419, type = "Hair" },
		short_slickback    = { id = 91371384982660, type = "Hair" },
		long_slickback     = { id = 88628972815271, type = "Hair" },
		cat_tail           = { id = 131236055012882, type = "Back" },
		poop_chain         = { id = 75235145555387, type = "Neck" },
		fat_suit           = { id = 15847012534, type = "Pants" },
		hot_dog            = { id = 82824821205570, type = "Back" },
		horse              = { id = 14375767508, type = "Pants" },
	},
	CLASSIC = {
		pinstripe_shirt = 5026215989,
		tie_and_shirt   = 15965613221,
		overalls_shirt  = 16698742476,
		overalls_pants  = 16284393816,
		nightclub_pants = 6829823768,
		waiter_shirt    = 15498234102,
		waiter_pants    = 110129781473480,
	},
	SKIN = {
		Color3.fromRGB(255, 220, 190), Color3.fromRGB(241, 196, 160),
		Color3.fromRGB(226, 178, 138), Color3.fromRGB(204, 146, 104),
		Color3.fromRGB(176, 118, 80),  Color3.fromRGB(146, 94, 62),
		Color3.fromRGB(114, 72, 48),   Color3.fromRGB(86, 56, 38),
	},
	INTERN_HEIGHT = 2.35,
	INTERN_HEAD_SCALE = 1.25,
	SIGN_TEXT = "BUY BUY BUY",
	ALLOW_BRANDED = true,
	WORKERS = 3,
}

--[[
	PRANKS (Services/Pranks.luau, 2026-09-30). Things that happen TO the
	players: costumes (NpcFactory.applyCostume), a balloon, a goblin on the
	bull. The owner: "people in poop stained undies, come on. There are so
	many funny things we can do." Every costume comes off at the bell, on a
	respawn, when the wearer leaves, and at the end of the run.

	The Fortune rows are colour rows (kind = "cosmetic", tier 0, once a day)
	and QUIET: Fortune telegraphs them and tells its listeners when they land,
	but draws no land banner, because only Pranks knows whose name goes on it.
	THE CHAIN and THE BIG HEAD are not rows: they are decided at the bell from
	the day's per-player P&L and put on at the next opening bell.
]]
Config.PRANKS = {
	CASUAL_SECONDS = 45,          -- CASUAL FRIDAY: everyone, in a random one of CASUAL_KINDS
	CASUAL_KINDS = { "HOT_DOG", "HORSE", "FAT_SUIT", "UNICORN_CENTAUR", "GOBLIN" },
	DEMOTED_SECONDS = 60,         -- intern-sized, then promoted back
	MEME_HEAD_CHANCE = 0.25,      -- LIQUIDATION FACE: the meme head instead of the ugly one
	MORNING_DELAY = 4,            -- seconds after the opening bell before THE CHAIN / BIG HEAD go on
	BANNER_HOLD = 4.5,
	BALLOON = { TEXT = "SORRY FOR YOUR LOSS", LENGTH = 5.5, SIZE = 2.4, LIFT = 1.25 },
}
local PRANK_ROWS = {
	{ id = "PRANK_CASUAL_FRIDAY", label = "THE DRESS CODE",
		telegraph = "HR HAS SENT AN EMAIL ABOUT THE DRESS CODE",
		headline = "IT IS CASUAL FRIDAY", blurb = "It is Tuesday." },
	{ id = "PRANK_TAIL", label = "THE TAIL",
		telegraph = "SOMEBODY HAS BEEN TO THE PARTY SHOP",
		headline = "SOMEBODY HAS PINNED A TAIL ON SOMEBODY", blurb = "Do not tell them." },
	{ id = "PRANK_CLOWN_SHOES", label = "THE SHOES",
		telegraph = "A PARCEL HAS ARRIVED FOR SOMEBODY ON THE FLOOR",
		headline = "SOMEBODY'S SHOES HAVE ARRIVED", blurb = "They were expensive." },
	{ id = "PRANK_LAUNDRY_DAY", label = "LAUNDRY DAY",
		telegraph = "SOMEBODY'S WASHING MACHINE HAS BROKEN",
		headline = "SOMEBODY HAS COME IN ON LAUNDRY DAY", blurb = "Everybody is to act normal." },
	{ id = "PRANK_GOBLIN_BULL", label = "THE BULL",
		telegraph = "SOMETHING SMALL AND GREEN IS COMING UP IN THE LIFT",
		headline = "THERE IS A GOBLIN ON THE BULL", blurb = "It is an intern. Probably." },
	{ id = "PRANK_DEMOTED", label = "HUMAN RESOURCES",
		telegraph = "HR WOULD LIKE A WORD WITH SOMEBODY",
		headline = "SOMEBODY HAS BEEN DEMOTED TO INTERN", blurb = "Effective immediately." },
	{ id = "PRANK_BALLOON", label = "A DELIVERY",
		telegraph = "A DELIVERY HAS COME UP IN THE LIFT",
		headline = "SOMEBODY HAS BEEN SENT A BALLOON", blurb = "Nobody has died." },
}
for _, row in ipairs(PRANK_ROWS) do
	row.kind = "cosmetic"
	row.once = true
	row.quiet = true
	table.insert(Config.COLOUR_EVENTS, row)
	Config.EVENT_TIERS[row.id] = 0
end

--[[
	THE LARP STUNTS (Services/Stunts.luau, 2026-09-30). The owner: "We do need
	more LARP events — on the more serious side — look into what people do
	online." LARPing, 2026: fake-flexing a life you cannot afford. Rented
	supercars, staged private-jet photo sets, empty luxury bags, prop money
	for course shoots, edited P&L screenshots, bought followers. Played
	completely straight; the firm is broke and everybody can see it. No real
	brands anywhere. Same rules as the first four: once a day, during
	TRADING, owned forever, torn down at the bell, nothing touches a price.

	Two flex wearables in two new WORN slots: the watch on your wrist and
	the ice round your neck, so they can be worn with an `accessory` item.
]]
local FLEX_STUNTS = {
	{ id = "SCREENSHOT", name = "The Screenshot", cost = 18_000, kind = "stunt",
	  desc = "Posts today's P&L to the whole floor. The number has been improved. The real one is in the small print." },
	{ id = "JET_SET", name = "The Jet Set", cost = 42_000, kind = "stunt",
	  desc = "A private-jet cabin is built beside your desk for one photograph. It is plywood. The likes come in, and then they go." },
	{ id = "RENTAL", name = "The Rental", cost = 38_000, kind = "stunt",
	  desc = "A saloon is delivered by the lift, with a man from the rental company. The car has to be back by five." },
	{ id = "BOXES", name = "The Boxes", cost = 15_000, kind = "stunt",
	  desc = "Six shopping bags from a shop with no name, arranged beside your desk. Anybody may look inside." },
	{ id = "COURSE", name = "The Course", cost = 28_000, kind = "stunt",
	  desc = "A ring light, a stack of money and two rows of interns. You are now teaching. The money is a prop and says so." },
	{ id = "FOLLOWERS", name = "The Followers", cost = 22_000, kind = "stunt",
	  desc = "Six identical interns stand behind you for the rest of the day and applaud whenever the bank goes up." },
	{ id = "PARTY", name = "The Party", cost = 60_000, kind = "stunt",
	  desc = "The lights go down, a disco ball comes down, a DJ comes up in the lift. It is a weekday afternoon." },

	{ id = "THE_WATCH", name = "The Watch", cost = 30_000, kind = "wrist",
	  desc = "It is on loan. The shop has your passport." },
	{ id = "THE_ICE", name = "The Ice", cost = 26_000, kind = "neck",
	  desc = "Iced out. The ice is acrylic." },
}
for _, item in ipairs(FLEX_STUNTS) do
	table.insert(Config.COSMETICS, item)
end
table.insert(Config.COSMETIC_SLOTS, { kind = "wrist", label = "ON YOUR WRIST", order = 9, worn = true })
table.insert(Config.COSMETIC_SLOTS, { kind = "neck", label = "ROUND YOUR NECK", order = 10, worn = true })

Config.STUNTS.FLEX = {
	SCREENSHOT = {
		HOLD = 7,              -- seconds the screenshot is on everybody's screen
		MULT_MIN = 40,         -- the improved number is the real one (at least FLOOR) times this...
		MULT_MAX = 140,        -- ...to this
		FLOOR = 4_000,
	},
	JET_SET = {
		SECONDS = 40,          -- the set stands this long (the bell takes it sooner)
		LIKES_PEAK = 48_000,   -- the counter climbs to about this
		CLIMB = 9,             -- seconds to climb
		DROP = 0.9,            -- then loses this share of them
	},
	RENTAL = {
		SECONDS = 45,          -- parked this long, then collected
		SCALE = 0.7,           -- CAR_RentedSaloon is 6.7 wide; the lift doors open 4.95
		SPEED = 6,
	},
	BOXES = { COUNT = 6 },
	COURSE = { SECONDS = 45, ROWS = 2, PER_ROW = 3 },
	FOLLOWERS = { COUNT = 6, CLAP_SECONDS = 1.6, MIN_RISE = 1 },
	PARTY = { SECONDS = 40, HYPE_MEN = 2, BOTTLE_GIRLS = 2 },
}

--[[
	THE WOMEN'S BODY (2026-09-30). The owner, after the party: the bottle girls
	on the blocky body "look really weird… they look like dudes". The men keep
	the normal blocky body; the women (bottle girls, sunbathers) get Roblox's
	own free "Woman" package, bundle 239 (verified on the catalog API: five
	body parts and a dynamic "Woman Face - Head", all by Roblox).
]]
Config.NPC_LOOK.HEADS.woman = 10725626210
-- THE RENTAL redone (2026-09-30): full size, revealed under a cover, dancing
Config.STUNTS.FLEX.RENTAL.DANCE_EVERY = 12   -- seconds between rounds of the bounce
Config.STUNTS.FLEX.RENTAL.SCALE = 1.0        -- the SUV is full size now (not through the lift)
Config.NPC_LOOK.WOMAN_BODY = {
	Torso = 86499666, RightArm = 86499698, LeftArm = 86499716,
	LeftLeg = 86499753, RightLeg = 86499793,
}

-- ═════════════════════════════════════════════════════════════════════
-- 2026-09-30 (late): the owner's answers, and the unused cast put to work
-- ═════════════════════════════════════════════════════════════════════
-- CASUAL FRIDAY is the poop-stained underwear, on everybody. (Owner: "casual
-- friday should be the underwear with poop stains".) The costumes it used to
-- hand out at random (hot dog, horse, fat suit, centaur, goblin) are still
-- in NpcFactory.COSTUME_KINDS for anything else that wants them.
Config.PRANKS.CASUAL_KINDS = { "POOP_UNDIES" }

-- WOLF IS BIGGER (owner: "yes"). Measured with Dev/MarketSweep, 10 seeds, the
-- news feed simulated, whole-day high-low as % of the open:
--   Intern 6.3   Broker 7.5   Shark 9.2 -> 9.5   Wolf 10.6 -> 14.8
-- Volatility alone barely moves it (the phase drift scales DOWN with Wolf's
-- low trendPersistence); the bigger bursts are what make the day bigger.
-- Spike, span and run stay inside the healthy bands MarketSweep documents.
for _, d in ipairs(Config.DIFFICULTIES) do
	if d.id == "Shark" then
		d.volatilityMult = 1.40
	elseif d.id == "WolfOfWallSt" then
		d.volatilityMult = 2.00
		d.burstSize = 0.045
	end
end

-- The visitors nothing used to send (SetPieces):
--   PLUMBER    the bathroom shuts; DELAY s later he comes up in the lift,
--              looks at the door for LOOK s, and leaves without touching it
--   COURIER    THE WIRE: she crosses the floor on the telegraph; caught (the
--              SEC agent is on the floor) she puts her hands up and is
--              walked back to the lift
--   SUNBATHERS the pool party's guests, out of the lift, onto the lounger
--              and into the puddles, home when the water drains
--   PIZZA      one intern in every swarm is carrying a pizza
Config.SET_PIECES.PLUMBER = { DELAY = 6, LOOK = 9, WALK_SPEED = 7 }
Config.SET_PIECES.COURIER = { WALK_SPEED = 9, HANDS_UP = 4 }
Config.SET_PIECES.POOL.SUNBATHERS = 3
Config.SET_PIECES.INTERNS.PIZZA = true
-- The courier who now actually crosses the floor is NPC_Courier, on the men's
-- body; the caught headline said SHE. Nobody's pronoun now.
for _, e in ipairs(Config.FORTUNE_EVENTS) do
	if e.id == "WIRE" then e.caughtHeadline = "THE COURIER WAS STOPPED AT THE LIFT" end
end

-- ═════════════════════════════════════════════════════════════════════
-- PURCHASES (2026-10-02)
-- Services/Purchases.luau owns ProcessReceipt and pass ownership. The ids
-- live in Config.ROBUX above (still 0); docs/MONETIZATION_SETUP.md says
-- which ones to create and where each id is pasted.
--
-- A Robux row is ON SALE when BOTH are true:
--   1. its id in Config.ROBUX is non-zero (Andrew creates it), and
--   2. DELIVERS[sku] is true — the game can actually hand over what the
--      row's description promises.
-- Rule 2 exists because five of the six passes describe content that is not
-- built (the corner desk, four suits, the gold gun finish, the emotes, the
-- loadouts). Selling a pass that delivers nothing is the one thing worse
-- than not selling it, so those rows stay NOT YET even with a real id until
-- their content lands and the flag below is flipped. The three rows that
-- deliver today: the bundle (three Cash cosmetics, unlocked outright), the
-- snack and the round.
-- ═════════════════════════════════════════════════════════════════════
Config.PURCHASES = {
	DELIVERS = {
		PASS_FLOOR_BOSS      = false,  -- corner desk, gold, typed nameplate: not built
		PASS_WARDROBE        = false,  -- four Robux-only suits: not built
		PASS_GOLD_FLEX       = false,  -- gold gun finish, face on the notes: not built
		PASS_CHANT           = false,  -- emotes: not built
		PASS_LOADOUT         = false,  -- saved loadouts: not built
		BUNDLE_SIGNING_BONUS = true,   -- grants its `contents` into profile.cosmetics
		PROD_SNACK           = true,   -- Interactables:giveSnack
		PROD_ROUND           = true,   -- Interactables:giveRound + the PA banner
	},

	-- Pass ownership (UserOwnsGamePassAsync is a web call).
	OWNS_RETRIES   = 3,     -- attempts per lookup
	OWNS_BACKOFF   = 0.6,   -- seconds, times the attempt number
	OWNS_FALSE_TTL = 60,    -- seconds a "does not own" answer is trusted; "owns" is trusted for the session

	-- Receipts.
	PROFILE_WAIT = 10,      -- seconds a receipt waits for the buyer's profile to load
	RECEIPT_CAP  = 100,     -- PurchaseIds kept per profile (Roblox only re-sends ungranted ones)

	-- THE SNACK. Six labelled buttons; you get the one you pressed. Each is a
	-- Tool you hold; clicking eats it. `colour` is a key in InteractDefs.COLOR.
	SNACKS = {
		{ id = "A1", name = "Salted Crisps",    colour = "gold" },
		{ id = "A2", name = "Pretzels",         colour = "orange" },
		{ id = "A3", name = "A Chocolate Bar",  colour = "red" },
		{ id = "B1", name = "Peanuts",          colour = "beige_dark" },
		{ id = "B2", name = "Mints",            colour = "teal" },
		{ id = "B3", name = "Gum",              colour = "white" },
	},
}

function Config.robuxDelivers(sku: any): boolean
	return typeof(sku) == "string" and Config.PURCHASES.DELIVERS[sku] == true
end

-- The one test for "can this row be bought right now". Used by the server
-- (Purchases refuses anything else) and by both clients.
function Config.robuxOnSale(row: any): boolean
	if typeof(row) ~= "table" then return false end
	return (tonumber(row.id) or 0) > 0 and Config.robuxDelivers(row.sku)
end

-- Replaces the version in the ROBUX block: "live" now means at least one row
-- is actually on sale, not merely that an id exists.
function Config.robuxLive(): boolean
	for _, r in ipairs(Config.ROBUX) do
		if Config.robuxOnSale(r) then return true end
	end
	return false
end

function Config.robuxByProductId(kind: string, id: any)
	local n = tonumber(id) or 0
	if n <= 0 then return nil end
	for _, r in ipairs(Config.ROBUX) do
		if r.kind == kind and tonumber(r.id) == n then return r end
	end
	return nil
end

--[[
	THE OWNERSHIP SWITCH (proposal §4). ENFORCE_COSMETIC_OWNERSHIP stays
	false. Enforcement turns on BY ITSELF the day every gamepass row in
	Config.ROBUX has a real id — that is the day "real passes exist", which
	was the condition Andrew set. To force it on earlier, the one line is:
	    Config.ENFORCE_COSMETIC_OWNERSHIP = true
	Main reads this function once at boot.
]]
function Config.allPassIdsSet(): boolean
	local n = 0
	for _, r in ipairs(Config.ROBUX) do
		if r.kind == "pass" then
			n += 1
			if (tonumber(r.id) or 0) <= 0 then return false end
		end
	end
	return n > 0
end

function Config.cosmeticOwnershipEnforced(): boolean
	return Config.ENFORCE_COSMETIC_OWNERSHIP == true or Config.allPassIdsSet()
end

--[[
	The compliance asserts, on top of the ROBUX block's "every row states
	what it gives". A failure here stops the server at boot, which is the
	point: these are the lines nobody gets to cross by accident.
	  * No row sells Cash or a multiplier on it (proposal §1.3, her decision).
	  * A developer product is CONSUMABLE: it may not carry `contents`, so it
	    can never unlock something permanent that a pass should be selling.
	  * Every row has a DELIVERS entry, so a new row cannot go on sale
	    without somebody deciding that it delivers.
]]
for _, r in ipairs(Config.ROBUX) do
	assert(r.cash == nil and r.cashMult == nil and r.multiplier == nil,
		("Config.ROBUX %s sells Cash or a multiplier — ruled out (MONETIZATION_PROPOSAL §1.3)"):format(tostring(r.sku)))
	assert(r.kind ~= "product" or r.contents == nil,
		("Config.ROBUX %s is a developer product with permanent contents — products must be consumable"):format(tostring(r.sku)))
	assert(Config.PURCHASES.DELIVERS[r.sku] ~= nil,
		("Config.ROBUX %s has no Config.PURCHASES.DELIVERS entry"):format(tostring(r.sku)))
end

-- ═════════════════════════════════════════════════════════════════════
-- EVENTS BATCH (2026-10-02) — this month's memes, as situations in the
-- office (research and sources: docs/MEMES_2026_09.md). Eleven events
-- across the four kinds. Every costume and prop comes off at the bell, on a
-- respawn or leave, and at the end of the run, like everything before them.
-- ═════════════════════════════════════════════════════════════════════

-- ── MARKET (Config.EVENTS, scheduled by Events; copy in Events.EVENT_COPY)
-- POLYESTER RALLY: the month's word for fake-fancy. A ticker goes up fast,
-- then gives back MORE than it made (recover 1.4 = 140% retrace).
table.insert(Config.EVENTS, {
	id = "POLYESTER_RALLY", label = "POLYESTER RALLY", kind = "ramp",
	scope = "one", magnitude = 0.09, duration = 8, recover = 1.4,
	weight = 8, minDay = 1,
	telegraph = "A MAN WITH A RING LIGHT HAS MENTIONED A TICKER",
	headline  = "POLYESTER RALLY — IT LOOKS EXPENSIVE",
	blurb     = "It went up very fast. Check the label.",
	tint = "up",
})
Config.EVENT_TIERS.POLYESTER_RALLY = 1
-- COSTUME SEASON: Halloween pulled forward, and everybody is going as a
-- banana. Bananacorp rallies and keeps most of it.
table.insert(Config.EVENTS, {
	id = "COSTUME_SEASON", label = "COSTUME SEASON", kind = "ramp",
	scope = "BNN", magnitude = 0.10, duration = 16, recover = 0.3,
	weight = 6, minDay = 1,
	telegraph = "THE COSTUME SHOPS HAVE OPENED A MONTH EARLY",
	headline  = "EVERYBODY IS GOING AS A BANANA",
	blurb     = "It is the second of October. The costumes are already gone.",
	tint = "up",
})
Config.EVENT_TIERS.COSTUME_SEASON = 0

-- TEXT FROM A (Fortune kind "tip"): an unknown number names a ticker and a
-- direction, signed A. DELAY s later the ticker moves MOVE one way or the
-- other. A is right at RIGHT_CHANCE; once the bull is rubbed today, at
-- BULL_RIGHT_CHANCE (the bull is luck on a two-sided event). In the curse
-- pool, tier 1: a tip that is wrong half the time is a trap until it is not.
table.insert(Config.FORTUNE_EVENTS, {
	id = "TEXT_FROM_A", good = false, kind = "tip", tint = "warn",
	label = "UNKNOWN NUMBER",
	telegraph = "A PHONE ON THE FLOOR HAS LIT UP. NO CALLER ID",
	headline = "A TEXT FROM A",
	blurb = "Unknown number. Signed A. Nobody on the floor knows an A.",
})
Config.EVENT_TIERS.TEXT_FROM_A = 1
Config.TEXT_FROM_A = { DELAY = 9, MOVE = 0.06, RIGHT_CHANCE = 0.5, BULL_RIGHT_CHANCE = 0.75 }

-- ── PRANKS AND SCENES (colour rows, tier 0, once a day). `quiet` rows: the
-- service that knows WHO draws the named banner.
Config.PRANKS.LONG_NARROW_SECONDS = 60
local BATCH_COLOUR = {
	-- Pranks: STRETCHED on somebody (the shape memes, no country named)
	{ id = "PRANK_LONG_NARROW", label = "THE SHAPE", quiet = true,
		telegraph = "SOMEBODY IS HAVING TROUBLE GETTING THROUGH THE DOOR",
		headline = "SOMEBODY HAS COME IN LONG AND NARROW", blurb = "They came in like that." },
	-- SetPieces: an officer cuffs somebody in cuffs four sizes too big
	{ id = "CUFFS", label = "COMPLIANCE", quiet = true,
		telegraph = "COMPLIANCE IS COMING UP IN THE LIFT",
		headline = "COMPLIANCE HAS DETAINED SOMEBODY", blurb = "The cuffs are a size XXL." },
	-- SetPieces: a short round raccoon, unbothered, on somebody's desk
	{ id = "RACCOON", label = "THE RACCOON", quiet = true,
		telegraph = "SOMETHING IS IN THE CEILING",
		headline = "THERE IS A RACCOON ON SOMEBODY'S DESK", blurb = "He is not in a hurry." },
	-- SetPieces: the mentor nobody booked, with a flipchart
	{ id = "THINGS_TO_SAY", label = "THE MENTOR",
		telegraph = "A MAN WITH A FLIPCHART IS IN THE LIFT",
		headline = "A MENTOR HAS SET UP ON THE FLOOR",
		blurb = "Nobody booked him. The interns are taking notes." },
	-- SetPieces: Halloween a month early; a ghost who stands behind you
	{ id = "SPOOKY_SEASON", label = "THE DECORATIONS",
		telegraph = "FACILITIES HAVE BEEN TO THE PARTY SHOP",
		headline = "THE OFFICE HAS DONE HALLOWEEN EARLY",
		blurb = "It is the second of October. The ghost is an intern." },
	-- SetPieces + the TV: a headshot and your worst trade of the day
	{ id = "THROWBACK", label = "THE TV", quiet = true,
		telegraph = "SOMEBODY HAS GOT INTO THE TV",
		headline = "WHAT I LOOKED LIKE WHEN", blurb = "It is on the big screen." },
}
for _, row in ipairs(BATCH_COLOUR) do
	row.kind = "cosmetic"
	row.once = true
	table.insert(Config.COLOUR_EVENTS, row)
	Config.EVENT_TIERS[row.id] = 0
end

Config.SET_PIECES.CUFFS = {
	WALK_SPEED = 11,   -- the officer, out of the lift to the victim
	HOLD = 4,          -- seconds the cuffs stay on before they slide off
	REACH = 3.2,       -- how close he stops
}
Config.SET_PIECES.RACCOON = {
	SPEED = 3.0,       -- studs per second. A player walks 16. Shooing does not change it.
	MAX_SECONDS = 75,  -- he leaves on his own after this, at the same speed
}
Config.SET_PIECES.THINGS_TO_SAY = {
	SECONDS = 42,      -- the seminar, then he packs up
	PAGE = 7,          -- seconds per page of the flipchart
	INTERNS = 4,
	PAGES = {
		{ "THINGS TO SAY TO YOUR RISK MANAGER", "It is not a loss until I sell.", "I have a feeling about it.", "Respectfully, it is coming back." },
		{ "THINGS TO SAY TO THE SEC", "Define insider.", "I was testing the button.", "My lawyer is in the lift." },
		{ "THINGS TO SAY AFTER A MARGIN CALL", "That was the plan.", "I am long-term now.", "Who wants lunch." },
		{ "THINGS TO SAY TO YOUR LANDLORD", "The rent is in BTC.", "It is a long position.", "Can I pay you in exposure." },
		{ "THINGS TO SAY IN YOUR REVIEW", "I prefer to be measured on vibes.", "I lost less than I could have.", "Is this about the chimp." },
	},
}
Config.SET_PIECES.SPOOKY = {
	SECONDS = 50,      -- the decorations and the ghost, then gone
	PUMPKINS = 6,      -- one per desk, up to this many
	GHOST_SPEED = 7,
	LINGER = 6,        -- seconds he stands behind each person
}
Config.SET_PIECES.THROWBACK = { HOLD = 11 }   -- seconds the headshot is on the TV

-- ── LARP / FLEX STUNTS (Stunts, the `stunt` slot, once a day each)
local BATCH_STUNTS = {
	{ id = "THE_EDIT", name = "The Edit", cost = 24_000, kind = "stunt",
	  desc = "You stand very still while your best trades flash behind you, quickly, with lasers. It is 100% polyester." },
	{ id = "GLOW_UP", name = "The Glow Up", cost = 34_000, kind = "stunt",
	  desc = "Shades, a gold light and a wind machine for the rest of the hour. The wind machine is an intern with a desk fan." },
}
for _, item in ipairs(BATCH_STUNTS) do
	table.insert(Config.COSMETICS, item)
end
Config.STUNTS.FLEX.THE_EDIT = {
	SECONDS = 15,      -- the edit runs this long
	PANELS = 7,        -- screens on the wall behind you
	FLASH = 0.22,      -- seconds per cut
}
Config.STUNTS.FLEX.GLOW_UP = {
	SECONDS = 45,
	FAN_AHEAD = 3.4,   -- studs in front of you the fan intern walks (backwards)
}

-- ═════════════════════════════════════════════════════════════════════
-- (2026-10-05) Everything appended from OCT3 LANE A onward lives in
-- shared/ConfigLate.luau: this file passed Studio's 200,000-byte limit for a
-- script's Source. It is applied HERE, in the same order as before.
-- NEW BLOCKS GO IN ConfigLate.luau (end of its function), not here.
-- ═════════════════════════════════════════════════════════════════════
require(script.Parent:WaitForChild("ConfigLate"))(Config)
-- (2026-10-22) ConfigLate reached 194 KB, so new blocks go in ConfigLate2.
require(script.Parent:WaitForChild("ConfigLate2"))(Config)

return Config
