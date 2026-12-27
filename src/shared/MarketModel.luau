--!strict
--[[
	MarketModel — the simulation that makes BrokeStreet's charts look like a
	real market instead of a wiggly line.

	────────────────────────────────────────────────────────────────────────
	READ THIS BEFORE YOU ADD A PATTERN LIBRARY BACK

	There was one. Fourteen named formations — Bart, bull flag, double top,
	head and shoulders — one rolled per asset per day, price sprung along the
	keyframes with noise on top. It shipped, it got playtested, and it died in
	one sentence:

		"You only have 14 patterns and two of them are just straight lines and
		those are the only two I see... there's no fun in you playing 300
		seconds and the only thing you see is maybe a positive slope line and a
		negative slope line... you're just predicting when things turn concave
		up and when things turn concave down."

	Three things were wrong with it and all three are structural, so no amount
	of adding a fifteenth pattern would have saved it:

	1. SHAPES IN A REAL MARKET ARE RESIDUE, NOT INPUT. A double top is what is
	   left behind when buyers ran out of money twice at the same price. It is
	   the FOOTPRINT of people trading against each other. Drawing the footprint
	   and sprinkling noise on it models the effect instead of the cause, and it
	   shows: the shape arrives on schedule whatever the price has been doing,
	   because nothing that happened caused it.
	2. A LIBRARY IS MEMORISABLE. Fourteen curves. Learn them, game solved.
	3. GRIND_UP and GRIND_DOWN were literally y = x and y = -x. With the two
	   staircases that was ~40% of Intern days spent watching a straight line.

	So: NOTHING IN THIS FILE DESCRIBES A SHAPE. Not one keyframe, not one path,
	not one "and then it turns here". Everything below is a FORCE, and the
	shapes fall out of the forces fighting. You will still see flags and double
	tops on the chart — more of them, and at every scale — but they will be
	there because of what the price did, which is the only version worth
	trading. If you find yourself about to write a curve, you have gone wrong.

	────────────────────────────────────────────────────────────────────────
	THE FORCES (all tuned in Config.MARKET — read its comments too)

	1. BANDS — the most important one. Three Ornstein-Uhlenbeck components with
	   half-lives 300s / 34s / 7s, each dx = -theta*x*dt + sigma*sqrt(dt)*N,
	   theta = ln2/halfLife, SUMMED. This is the whole reason the chart has
	   structure inside structure: real price series are roughly self-similar —
	   a one-minute chart and an hour chart look like each other — and summing
	   mean-reverting processes across timescales is what produces that. One
	   band on its own is a wandering line and looks exactly as boring as it
	   sounds. The sum is the background crowd's bid: where the market
	   collectively thinks this thing trades right now.

	2. PARTICIPANTS — momentum traders buy strength (an EMA of the last
	   MOMENTUM_MEMORY seconds of return); value traders fade extension away
	   from fair value, and ignore anything inside VALUE_DEADBAND so they do not
	   smother every small move. Their fight is what makes a trend persist and
	   then SNAP. The snap is emergent: it happens when the value side finally
	   outweighs the momentum side, which depends on how far and how fast price
	   ran. There is no timer and no keyframe anywhere in this file. If a turn
	   happens at 0.62 of the day it is a coincidence, and tomorrow it will not.

	3. LIQUIDITY AND IMPACT — every force above is an order FLOW, and flow moves
	   price by flow * IMPACT / liquidity. The book thins as recent volatility
	   rises (LIQUIDITY_FLOOR, LIQUIDITY_FADE), so the same order moves price
	   further exactly when the market is already moving. That single division
	   is where acceleration, gaps and air pockets come from — none of them are
	   drawn, they are what a constant force does against a vanishing book.

	4. STOP CASCADES — move more than STOP_TRIGGER inside STOP_WINDOW seconds
	   and resting stops fire, adding flow in the SAME direction, then
	   exhausting. Positive feedback into a thin book is a flash crash, and it
	   is scripted nowhere. STOP_COOLDOWN is what stops it eating itself.

	5. SELF-EXCITING VOLATILITY — a big move raises the intensity of the next
	   one, decaying back (EXCITE_*). Busy stretches and quiet stretches instead
	   of uniform jitter. This REPLACES the old GARCH term; the old one is gone
	   rather than sitting alongside, because two clustering models stacked on
	   each other is just one clustering model you cannot tune.

	6. LEVEL MEMORY — the last LEVEL_MEMORY swing highs and lows are remembered.
	   Price approaching one gets extra fading flow (that is resistance); price
	   breaking through releases flow beyond it (that is a breakout), and the
	   break often fails. This is the layer that makes the chart worth reading
	   for TIMING, which is deliberately the half of the skill the news feed
	   cannot supply: the feed tells you oil is going up, the chart tells you to
	   wait for the retest.

	7. BURSTS — and sometimes things just happen, at difficulty.burstsPerMin and
	   difficulty.burstSize. Asked for explicitly: "sometimes volatile based on
	   announcements or random whatnot... make the random bursts of randomness
	   increase throughout difficulties."

	NEWS IS NOT IN THAT LIST, and that is the point. applyShock() moves the
	asset's FAIR VALUE, not its price. The value traders and the fair-value pull
	then drag price toward the new level, so a headline is intermediated by the
	market instead of injected into it. That is more honest, it is why the peak
	overshoots and then retraces without anybody scripting a retrace, and it is
	why a headline leaves a permanent mark: the fair value keeps
	Config.SHOCK_PERMANENCE of the move forever, the rest decays. The behaviour
	documented in DESIGN.md §4 survives — measured, a +3.00% request peaks near
	+3.2% about 30s later and is still worth about +2.5% after two minutes
	(see applyShock).

	DIFFICULTY changes the market's CHARACTER, not its size:
	  trendPersistence  momentum gain up, value gain down. High and a move that
	                    starts keeps going, so the chart is readable. Low and
	                    every push gets faded — which is what a whipsaw IS.
	  volatilityMult    how violent it is (band sigma, bursts, stop flow).
	  burstsPerMin/Size how often things happen for no reason, and how hard.
	  correlation       how much of the two slow bands is one shared shock, so
	                    on WOLF the whole board moves as one and spreading risk
	                    across ten assets stops saving you. A negative beta
	                    (GOLD) takes the shared shock inverted, which is what
	                    makes flight-to-safety structural rather than decorative.

	Everything here is deterministic given a seed and runs on the server only.
	Prices are rounded to each asset's own tickSize on the way out — see
	prices(), and read the comment there before you "simplify" it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

-- Every constant below is read through an `or default` so that a stale
-- require() cache (an Edit session that loaded Config before these fields
-- existed) degrades to something sane instead of erroring at 6 Hz. It has
-- already happened once. Measure in a PLAY session.
local M = Config.MARKET or {}

--[[
	── THE VOLATILITY GAIN ───────────────────────────────────────────────

	One number that sets how big this market's own motion is, without changing
	anything about its character.

	WHY IT EXISTS. `Config.VOLATILITY_SCALE` was documented as "one dial for
	the whole market's nerve" and was, measured 2026-09-27, read by nothing in
	this module — its only reader in the entire game is a label in the
	terminal. The market had therefore never been calibrated against its own
	design target. Frame 05 and DESIGN.md §4 ask for daily moves of 1-2%;
	measured, a day covered a 15-20% range and an EIGHT SECOND window moved
	8-12%, which is more than a whole day is supposed to. That is why a 3%
	headline was invisible: it was smaller than the noise it arrived in.

	Hunting for a single constant to blame did not work, and the log records
	the sweep: BAND_GAIN is commented "this is the day-range dial" and cutting
	it SEVEN-FOLD moved the day range 18.0% -> 15.5%. Nothing else did better
	alone. The range is emergent from the interaction of the crowds, which is
	exactly what the model set out to be.

	WHAT THIS DOES. A similarity transform, not a damper. Every quantity
	measured in LOG-PRICE is multiplied by the gain; every dimensionless gain,
	rate, ratio and clamp is left alone. Price paths come out geometrically
	similar — same trends, same levels, same stop cascades, same patterns,
	same difficulty separation — just smaller. Nothing is smothered, because
	no force is weakened relative to any other force.

	The list below is therefore a UNITS list, not a taste list. A constant
	belongs in it if and only if it is a log-price or a log-price-per-second:

	  scaled      BANDS[].sigma, VALUE_DEADBAND, IMPACT (flow -> log-price),
	              STOP_TRIGGER, LEVEL_TOLERANCE, FAIR_WANDER, TREND_DRIFT,
	              EXTENSION_REF, MOM_REF_RETURN, NOISE_SIGMA,
	              LEVEL_SWING_REVERSAL, RET_CLAMP, difficulty.burstSize
	  not scaled  every *_GAIN, every *_MEMORY / *_TAU / halfLife,
	              LIQUIDITY_*, EXCITE_*, MOM_CLAMP, LIQ_THRESHOLD,
	              SENTIMENT_GAIN, BAND_GAIN, ASSET_VOL_REF, AMP_*

	NEWS AND EVENTS ARE DELIBERATELY NOT SCALED. A headline moves fair value
	by an absolute fraction from Config, and shrinking the market around it is
	the entire point: the same 3% headline that used to be lost in the tape is
	now several times the size of the noise. Retuning this gain retunes how
	loud the market is relative to the news, which is the ratio the whole
	signal-versus-noise pillar (DESIGN.md §5) rests on.
]]
local VOL_GAIN = tonumber(M.VOL_GAIN) or 1.0


local FALLBACK_BANDS = {
	{ halfLife = 300, sigma = 0.0030 },
	{ halfLife = 34, sigma = 0.0008 },
	{ halfLife = 7, sigma = 0.0003 },
}
-- A scaled COPY: Config.MARKET.BANDS is shared, and mutating it would compound
-- the gain every time this module is re-required.
local BANDS = {}
for i, b in ipairs(M.BANDS or FALLBACK_BANDS) do
	BANDS[i] = { halfLife = b.halfLife, sigma = b.sigma * VOL_GAIN }
end

local MOMENTUM_GAIN = M.MOMENTUM_GAIN or 0.08
local MOMENTUM_MEMORY = M.MOMENTUM_MEMORY or 9
local VALUE_GAIN = M.VALUE_GAIN or 0.20
local VALUE_DEADBAND = (M.VALUE_DEADBAND or 0.009) * VOL_GAIN
local LIQUIDITY_FLOOR = M.LIQUIDITY_FLOOR or 0.34
local LIQUIDITY_FADE = M.LIQUIDITY_FADE or 0.5
local IMPACT = (M.IMPACT or 0.0058) * VOL_GAIN          -- flow -> log-price, so it scales
local STOP_TRIGGER = (M.STOP_TRIGGER or 0.0135) * VOL_GAIN
local STOP_WINDOW = M.STOP_WINDOW or 6
local STOP_FLOW = M.STOP_FLOW or 0.58
local STOP_COOLDOWN = M.STOP_COOLDOWN or 18
local EXCITE_DECAY = M.EXCITE_DECAY or 0.945
local EXCITE_GAIN = M.EXCITE_GAIN or 2.4
local EXCITE_MAX = M.EXCITE_MAX or 3.4
local LEVEL_MEMORY = M.LEVEL_MEMORY or 8
local LEVEL_TOLERANCE = (M.LEVEL_TOLERANCE or 0.004) * VOL_GAIN
local LEVEL_DEFEND = M.LEVEL_DEFEND or 0.10
local LEVEL_BREAK = M.LEVEL_BREAK or 0.05
local FAIR_VALUE_PULL = M.FAIR_VALUE_PULL or 0.02
local FAIR_WANDER = (M.FAIR_WANDER or 0.0010) * VOL_GAIN
local PHASE_MIN = M.PHASE_MIN or 45
local PHASE_MAX = M.PHASE_MAX or 110
local TREND_DRIFT = (M.TREND_DRIFT or 0.0012) * VOL_GAIN
local PHASE_BLEND = M.PHASE_BLEND or 8

local SHOCK_DECAY = Config.MARKET_SHOCK_DECAY or 0.975
local SHOCK_PERMANENCE = Config.SHOCK_PERMANENCE or 0.60
local DEFAULT_DIFFICULTY = Config.DIFFICULTIES[2]

-- ── The tuning surface Config does not have yet ──────────────────────────
-- Config.MARKET says how hard each crowd pushes. These say what "one unit of
-- push", "one unit of extension" and "one unit of speed" MEAN for a given
-- asset, which is the part that has to be per-asset, plus the handful of
-- scales that connect Config.MARKET's numbers to each other.
--
-- It is a table rather than a wall of locals for one reason: tuning. A sweep
-- can set MarketModel.TUNING.BAND_GAIN and build a fresh model in the same
-- session, which is how every number in here was chosen. Read at step time, so
-- a change applies to models that already exist.
-- TODO(config): this whole table belongs next to Config.MARKET.
local T = {
	-- One unit of extension and one unit of speed are both PER ASSET. Without
	-- this, VALUE_DEADBAND (0.9%) is a shrug to DOGZ and a catastrophe to BRIK:
	-- the value crowd would smother the quiet assets flat and never show up for
	-- the wild ones. Scaling is square-root, not linear, for the reason it
	-- always was — DOGZ is ~8x BRIK's volatility but must not get 8x its day
	-- range, because a linear spread put DOGZ through a 40% day.
	ASSET_VOL_REF = 0.0040, -- roughly the median of Config.ASSETS
	AMP_EXPONENT = 0.50,
	AMP_MIN = 0.45,
	AMP_MAX = 1.70,

	-- How much of the summed band level an asset expresses, before the
	-- participants get a vote. This is the day-range dial.
	BAND_GAIN = 0.85,

	-- How hard the background crowd works to close the gap to the band level.
	-- The counterweight to VALUE_GAIN: their ratio decides what fraction of a
	-- sentiment swing actually reaches the tape. It is also a LOW-PASS: price
	-- cannot chase the 7-second band faster than this gain lets it, which is
	-- what stops the chart being a hairball.
	SENTIMENT_GAIN = 0.45,

	-- One unit of extension. Flows are normalised by this, so IMPACT means
	-- "price moves this much per second when one crowd is a full unit out of
	-- balance". VALUE_DEADBAND stays what it says it is — a deadband — and is
	-- subtracted before the normalisation.
	EXTENSION_REF = 0.030,

	-- One unit of speed: the per-second return that counts as "moving
	-- normally". Momentum, the liquidity fade and the excitement trigger are
	-- all measured against it, so they mean the same thing on every asset.
	-- Calibrated against the model's own realised speed — see NIGHT_LOG.
	MOM_REF_RETURN = 0.0013,
	MOM_CLAMP = 2.5, -- the momentum crowd cannot be infinitely convinced
	VOL_MEMORY = 6, -- seconds of |return| the book's depth reacts to
	LIQ_THRESHOLD = 1.35, -- how fast is "fast enough that the book thins"

	-- Excitement only listens to things that are genuinely events, and it
	-- feeds back into band sigma through a SQUARE ROOT. Both of those are load
	-- bearing. Feeding total speed back in linearly is a loop with gain > 1:
	-- the first version pinned every asset at EXCITE_MAX within ten seconds and
	-- stayed there, which is not volatility clustering, it is a stuck dial.
	EXCITE_THRESHOLD = 4.0,

	-- Microstructure. Every force above is smooth, and a price series with no
	-- white noise in it reads as a drawn curve however it was generated —
	-- orders arriving at random times are why a real candle has a ragged body.
	-- Candle HEIGHT lives here. At 0.0010-0.0020 a 3s candle was ~1/45 of the
	-- chart and the day read as "little Lego bricks" (playtest 2026-09-27);
	-- 0.0060 puts a Broker candle near 1/20, RSE2's proportion. It is mean
	-- reverted by SENTIMENT_GAIN, so it makes candles tall, not days wide.
	NOISE_SIGMA = 0.0060,

	-- How far price must pull back from a running extreme before that extreme
	-- is accepted as a swing worth remembering. Too small and every tick is a
	-- level, and then everything is resistance and nothing is.
	LEVEL_SWING_REVERSAL = 0.0060,
	BREAK_FLOW_TAU = 3.5, -- seconds a breakout's released flow lasts
	STOP_FLOW_TAU = 2.2, -- seconds a stop cascade keeps firing
	FAIL_BREAK_WINDOW = 25, -- seconds a break must hold to count as held

	-- Safety rail. A cascade into a thin book is meant to be violent; it is not
	-- meant to be a 30% candle. Never hit in normal play.
	RET_CLAMP = 0.06,

	BURST_UP_CHANCE = 0.48, -- air pockets are a little more common than squeezes

	-- How long a headline and a burst take to be absorbed. Both used to land in
	-- a single step, and measured over 30-candle windows that made the biggest
	-- candle ~20x the median one — the "flat, flat, cliff" chart. Real news is
	-- digested over several candles, which is what reads as a sell wave.
	NEWS_RAMP = 14, -- seconds, linear

	-- Fair value's very slow pull back to the asset's configured price. Trend
	-- phases and news are random walks on fair value, and across a long run
	-- they stacked: measured, one asset drifted +241% over ten Broker days.
	-- A 20-minute half-life is invisible inside a 5-minute day and keeps a
	-- ten-day run within sensible distance of the prices on the design sheet.
	FAIR_HOME_HALFLIFE = 1200,
	BURST_RAMP = 5, -- seconds, linear

	-- U-shaped intraday volatility: loud at the open and the close, quiet in
	-- the middle. Config.TRADING_BEATS names these out loud in the UI, so the
	-- shape has to actually exist. It is a schedule for VOLATILITY, not for
	-- price: it says how loud the day is, never which way it goes.
	INTRADAY_BASE = 0.78,
	INTRADAY_EDGE = 0.72,
}

local MarketModel = {}
MarketModel.__index = MarketModel
MarketModel.TUNING = T

export type Regime = "CALM" | "NORMAL" | "CHOPPY" | "PANIC"
export type MarketPhase = "EXPANSION" | "SELL-OFF" | "CHOP"

--[[
	Apply the volatility gain to T's log-price members.

	Done here, after the literal, rather than inline on each line: the table
	above should keep reading as the numbers that were actually chosen and
	argued about, with the one global scale applied visibly in one place. The
	keys below are the T entries whose units are log-price or log-price per
	second — the same units test as the list in the VOL_GAIN comment. Anything
	not named here is a ratio, a gain or a clock and must not be touched.
]]
if VOL_GAIN ~= 1 then
	for _, k in ipairs({
		"EXTENSION_REF",        -- one unit of extension, in log-price
		"MOM_REF_RETURN",       -- one unit of speed, log-price per second
		"NOISE_SIGMA",          -- microstructure texture, added to dL directly
		"LEVEL_SWING_REVERSAL", -- how far a swing must reverse to lay a level
		"RET_CLAMP",            -- the per-step return limiter
	}) do
		T[k] = T[k] * VOL_GAIN
	end
end

local PHASE_OF_DIR = { [1] = "EXPANSION", [-1] = "SELL-OFF", [0] = "CHOP" }

local REGIME_PARAMS = {
	CALM = { dwell = 55 },
	NORMAL = { dwell = 70 },
	CHOPPY = { dwell = 40 },
	PANIC = { dwell = 18 },
}

local function betaUnitOf(a): number
	return math.clamp(a.beta or 1, -1, 1)
end

local function sign(x: number): number
	return (x > 0 and 1) or (x < 0 and -1) or 0
end

-- ── Price history ring ───────────────────────────────────────────────────
-- Stop cascades need "what was the price STOP_WINDOW seconds ago", exactly,
-- not an EMA proxy: the whole point of a stop is that it is a level someone
-- left resting, and an EMA would smear the trigger out until the cascade never
-- quite fires. A fixed ring keeps it O(window) with no allocation.
local RING = 128

local function ringPush(s, t: number, l: number)
	s.ringI = s.ringI % RING + 1
	s.ringT[s.ringI] = t
	s.ringL[s.ringI] = l
	if s.ringN < RING then
		s.ringN += 1
	end
end

local function ringLookback(s, now: number, window: number): number
	local oldest = s.ringL[s.ringI]
	for j = 0, s.ringN - 1 do
		local idx = (s.ringI - j - 1) % RING + 1
		local t = s.ringT[idx]
		oldest = s.ringL[idx]
		if now - t >= window then
			return oldest
		end
	end
	return oldest
end

function MarketModel.new(assets, seed: number?)
	local self = setmetatable({}, MarketModel)
	self.rng = Random.new(seed or (os.clock() * 1e6) % 2 ^ 31)
	self.assets = assets
	self.elapsed = 0
	self.dayLength = 300
	self.difficulty = DEFAULT_DIFFICULTY

	-- The regime is an OUTPUT now, not an input. It used to be a hidden state
	-- machine that multiplied volatility, which is exactly the "describe the
	-- effect" mistake the pattern library made: the market was panicking
	-- because a die said so. Now it is a NAME for what the excitement and the
	-- book are already doing, so the wall display can say PANIC at the moment
	-- the chart is actually panicking. setRegime() still exists and still
	-- forces a label, because the UI is allowed to be told what to say.
	self.regime = "NORMAL" :: Regime
	self.regimeHold = 0
	self.burstTimer = 0

	-- The named, market-wide trend phase. See _rollMarketPhase.
	self.marketPhase = "CHOP" :: MarketPhase
	self.marketDir = 0
	self.marketStr = 0
	self.marketPhaseLeft = 0

	self.state = {}
	for i, a in ipairs(assets) do
		local ratio = (a.volatility or T.ASSET_VOL_REF) / T.ASSET_VOL_REF
		local ampScale = math.clamp(ratio ^ T.AMP_EXPONENT, T.AMP_MIN, T.AMP_MAX)
		local price = a.startPrice

		local bandX = table.create(#BANDS, 0)

		self.state[i] = {
			price = price,
			open = price,
			-- Fair value. News moves this and nothing else does; the drift is
			-- the only other thing that touches it. Price orbits it.
			fair = price,
			fairShock = 0, -- the decaying, NON-permanent part of a headline
			newsRamps = {}, -- headlines still being absorbed: { left, rate }
			-- this asset's private trend phase (see TREND PHASES in Config)
			trendDir = 0,
			trendStr = 0,
			trendLeft = 0,
			trendDrift = 0, -- eased toward the target, log-return per second
			burstLeft = 0, -- a burst still being absorbed, log units
			burstRate = 0,

			bandX = bandX,
			sentiment = 0, -- summed band level, in log units

			mom = 0, -- EMA of per-second log return
			recentVol = T.MOM_REF_RETURN * ampScale,
			excite = 1,
			lastRet = 0,

			stopFlow = 0,
			stopCooldown = 0,
			breakFlow = 0,

			levels = {}, -- remembered swing highs/lows, as log prices
			swingHi = math.log(price),
			swingLo = math.log(price),
			swingDir = 0,
			pendingBreaks = {},

			ringT = table.create(RING, 0),
			ringL = table.create(RING, math.log(price)),
			ringI = 1,
			ringN = 1,

			-- per-asset scales. Recomputed on the fly in step() from ampScale
			-- so a tuning sweep does not have to rebuild the model.
			ampScale = ampScale,
			devRef = VALUE_DEADBAND * ampScale,
			momRef = T.MOM_REF_RETURN * ampScale,
			tickSize = a.tickSize or 0.01,

			-- tuning counters (see structureOf/debugStats)
			breaks = 0,
			failedBreaks = 0,
		}
	end

	return self
end

--[[
	Set the active difficulty row (a row of Config.DIFFICULTIES, not its id).

	Takes effect immediately — every term it touches is read on each step, so
	there is nothing to re-roll and nothing to wait for. That is a property of
	modelling forces rather than shapes: there is no "day's formation" that a
	mid-day difficulty change could contradict.

	Safe to never call: the model defaults to Broker, which is the difficulty
	every other number in the game is tuned against.
]]
function MarketModel:setDifficulty(difficulty)
	if typeof(difficulty) == "table" then
		self.difficulty = difficulty
	end
end

-- Box-Muller. The tails here are meant to come from cascades and bursts —
-- endogenous fat tails — so the base draw stays honestly Gaussian.
function MarketModel:_normal(): number
	local u1 = math.max(self.rng:NextNumber(), 1e-9)
	local u2 = self.rng:NextNumber()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

function MarketModel:_intradayVol(): number
	local t = math.clamp(self.elapsed / math.max(self.dayLength, 1), 0, 1)
	local u = 1 - math.sin(t * math.pi) -- 1 at the edges, 0 in the middle
	return T.INTRADAY_BASE + T.INTRADAY_EDGE * u * u
end

function MarketModel:setDayLength(seconds: number)
	self.dayLength = seconds
end

function MarketModel:progress(): number
	return math.clamp(self.elapsed / math.max(self.dayLength, 1), 0, 1)
end

function MarketModel:startDay()
	self.elapsed = 0
	for _, s in ipairs(self.state) do
		s.open = s.price
	end
	-- Deliberately NOT reset: bands, levels, fair value, excitement. The market
	-- does not forget yesterday's resistance at the opening bell, and a model
	-- that re-centres everything at t=0 announces the start of the day by going
	-- briefly flat. Continuity is free here and it is worth having.
end

--[[
	Apply a news or event move.

	`totalMove` is the FRACTIONAL move the caller wants to see — 0.03 means
	"about +3%". Callers do not pre-divide; the decay schedule is this module's
	business.

	The headline does NOT touch price. It moves FAIR VALUE, in two pieces:

	  * a permanent piece, SHOCK_PERMANENCE of the move, which is the repricing
	    — the market now genuinely believes this thing is worth more; and
	  * a transient piece, the rest, which decays at Config.MARKET_SHOCK_DECAY.
	    This is the overreaction, and it is real: the first print of a headline
	    is always worth more than the headline.

	Price then chases fair value, via FAIR_VALUE_PULL and via the value crowd
	(who care a great deal once price is several deadbands from fair), while the
	momentum crowd piles into the move and overshoots it. So the documented
	shape in DESIGN.md §4 — sharp reaction, partial retrace, lasting repricing —
	is not scripted anywhere: it is what a market made of those three crowds
	does to a repriced fair value. The move is absorbed over NEWS_RAMP seconds
	rather than in one step, so it reads as a wave across several candles.
	Measured (40 seeded pairs, BTC, +4% requested): +0.3% at 5s, +2.0% at 15s,
	peak ~+3.2% at 30s, settling near +2.5% two minutes later.
]]
function MarketModel:applyShock(assetIndex: number, totalMove: number)
	local s = self.state[assetIndex]
	if not s or totalMove == 0 then
		return
	end
	-- Events of kind "drift" call this every step with a sliver of their move;
	-- those are already spread out, and queueing them would stack ~80 ramps per
	-- asset. Apply slivers straight away.
	if math.abs(totalMove) < 0.003 then
		s.fair = math.max(1e-6, s.fair * math.exp(totalMove * SHOCK_PERMANENCE))
		s.fairShock += totalMove * (1 - SHOCK_PERMANENCE)
		return
	end
	-- Queued, not applied: see NEWS_RAMP. Each step feeds a slice of it into
	-- fair value until it is used up.
	local ramp = math.max(T.NEWS_RAMP, 1e-3)
	table.insert(s.newsRamps, { left = totalMove, rate = totalMove / ramp })
end

-- The UI is allowed to be told what to say. Holds a forced label for a while,
-- after which the derived one takes over again.
function MarketModel:setRegime(name: Regime, holdSeconds: number?)
	if REGIME_PARAMS[name] then
		self.regime = name
		self.regimeHold = holdSeconds or REGIME_PARAMS[name].dwell
	end
end

function MarketModel:_addLevel(s, logPrice: number)
	-- Ignore a level that is effectively one we already remember, otherwise a
	-- chop range stacks eight copies of the same price and defends it like a
	-- wall.
	local tol = LEVEL_TOLERANCE * s.ampScale
	for _, lvl in ipairs(s.levels) do
		if math.abs(lvl.p - logPrice) < tol then
			lvl.hits += 1
			return
		end
	end
	table.insert(s.levels, { p = logPrice, side = 0, hits = 1 })
	while #s.levels > LEVEL_MEMORY do
		table.remove(s.levels, 1)
	end
end

--[[
	TREND PHASES — the shape layer.

	Every other force in this file is local: it reacts to what price just did.
	None of them has an opinion about the next two minutes, which is why the
	chart had texture but no waves. A phase is that opinion: for 45-110s the
	market (and separately each asset) leans one way, by nudging FAIR VALUE, so
	the crowds above still decide how the lean plays out — pullbacks, overshoots
	and news all still happen inside a phase.

	Transitions are a small Markov chain rather than a coin flip, because real
	trends end in a range more often than in an instant reversal:
	  trend -> CHOP 45%, opposite trend 35%, same trend again 20%
	  CHOP  -> either trend 50/50
]]
function MarketModel:_phaseLength(): number
	local trend = (self.difficulty and self.difficulty.trendPersistence) or 1
	local len = PHASE_MIN + (PHASE_MAX - PHASE_MIN) * self.rng:NextNumber()
	return len * math.sqrt(math.clamp(trend, 0.3, 2))
end

function MarketModel:_nextDir(cur: number): number
	local u = self.rng:NextNumber()
	if cur == 0 then
		return (u < 0.5) and 1 or -1
	end
	if u < 0.45 then
		return 0
	elseif u < 0.80 then
		return -cur
	end
	return cur
end

function MarketModel:_rollMarketPhase()
	self.marketDir = self:_nextDir(self.marketDir)
	self.marketStr = (self.marketDir == 0) and 0 or (0.6 + 0.7 * self.rng:NextNumber())
	self.marketPhase = PHASE_OF_DIR[self.marketDir]
	self.marketPhaseLeft = self:_phaseLength()
end

function MarketModel:_rollAssetPhase(s)
	s.trendDir = self:_nextDir(s.trendDir)
	s.trendStr = (s.trendDir == 0) and 0 or (0.5 + 0.8 * self.rng:NextNumber())
	s.trendLeft = self:_phaseLength() * (0.7 + 0.5 * self.rng:NextNumber())
end

-- The named phase and how long it has left. Safe to put on the wire: it is
-- the same thing RSE2 prints in its status bar, and it says nothing about any
-- one asset.
function MarketModel:phase(): (MarketPhase, number)
	return self.marketPhase, math.max(self.marketPhaseLeft, 0)
end

function MarketModel:step(dt: number)
	dt = math.max(dt, 1e-4)
	self.elapsed += dt

	local diff = self.difficulty or DEFAULT_DIFFICULTY
	local volMult = diff.volatilityMult or 1
	local trend = diff.trendPersistence or 1
	local corr = math.clamp(diff.correlation or 0.60, 0, 0.98)
	local intraday = self:_intradayVol()

	-- One shared shock per slow band: the market-wide information flow. The
	-- fast band stays idiosyncratic because microstructure is not correlated —
	-- every asset's own order book is its own mess.
	local shared = { self:_normal(), self:_normal() }

	self.marketPhaseLeft -= dt
	if self.marketPhaseLeft <= 0 then
		self:_rollMarketPhase()
	end
	local blend = math.min(dt / math.max(PHASE_BLEND, 1e-3), 1)

	local panic, hot = 0, 0

	for i, a in ipairs(self.assets) do
		local s = self.state[i]
		local L = math.log(s.price)
		local now = self.elapsed
		-- per-asset scales, re-derived each step so a tuning sweep can change
		-- them without rebuilding the model
		s.devRef = VALUE_DEADBAND * s.ampScale
		s.momRef = T.MOM_REF_RETURN * s.ampScale

		-- ── Fair value ───────────────────────────────────────────────────
		-- Fair value WANDERS. With a fixed anchor every force above is a spring
		-- back to the open, and measured, the day could not go anywhere: R^2 of
		-- the close series sat near 0.1 against ~0.4 for a plain random walk.
		-- Real value drifts as information leaks in, so the anchor walks too —
		-- sharing the slow band's market-wide shock, which is what makes a
		-- WOLF board trend as one.
		local wz = self:_normal()
		local ww = corr * betaUnitOf(a)
		wz = ww * shared[1] + math.sqrt(math.max(0, 1 - ww * ww)) * wz
		local wander = FAIR_WANDER * s.ampScale * volMult * math.sqrt(dt) * wz
		-- trend phase: market lean (through beta and correlation) plus this
		-- asset's own lean, eased so a phase change never kinks the chart
		s.trendLeft -= dt
		if s.trendLeft <= 0 then
			self:_rollAssetPhase(s)
		end
		local mktPart = corr * betaUnitOf(a) * self.marketDir * self.marketStr
		local ownPart = (1 - corr) * s.trendDir * s.trendStr
		local target = TREND_DRIFT * s.ampScale * volMult * trend * (mktPart + ownPart)
		s.trendDrift += (target - s.trendDrift) * blend
		local home = -(math.log(s.fair) - math.log(a.startPrice)) * (math.log(2) / T.FAIR_HOME_HALFLIFE)
		s.fair = math.max(1e-6, s.fair * math.exp(((a.drift or 0) + s.trendDrift + home) * dt + wander))
		s.fairShock *= SHOCK_DECAY ^ (dt * 6) -- decay schedule is per sim step at 6 Hz
		for k = #s.newsRamps, 1, -1 do
			local r = s.newsRamps[k]
			local d = r.rate * dt
			if math.abs(d) >= math.abs(r.left) then
				d = r.left
				table.remove(s.newsRamps, k)
			else
				r.left -= d
			end
			s.fair = math.max(1e-6, s.fair * math.exp(d * SHOCK_PERMANENCE))
			s.fairShock += d * (1 - SHOCK_PERMANENCE)
		end
		local F = math.log(s.fair) + s.fairShock

		-- ── Bands: three timescales, summed ──────────────────────────────
		-- theta = ln2/halfLife, so each component forgets itself on its own
		-- clock. The sum is the self-similar part: whatever window of it you
		-- look at has smaller structure inside it.
		-- Excitement reaches the bands through a SQUARE ROOT. Linearly it is a
		-- feedback loop with gain above one: bigger moves raise excitement,
		-- excitement raises sigma, and every asset pins at EXCITE_MAX inside
		-- ten seconds and stays there for the rest of the session.
		local heat = math.sqrt(s.excite)
		local sentiment = 0
		local beta = a.beta or 1
		local betaUnit = math.clamp(beta, -1, 1)
		for b, band in ipairs(BANDS) do
			local theta = math.log(2) / math.max(band.halfLife, 0.01)
			local z
			local sharedZ = shared[b]
			if sharedZ then
				local w = corr * betaUnit
				z = w * sharedZ + math.sqrt(math.max(0, 1 - w * w)) * self:_normal()
			else
				z = self:_normal()
			end
			local x = s.bandX[b] or 0
			x += -theta * x * dt + band.sigma * math.sqrt(dt) * z * heat * intraday * volMult
			s.bandX[b] = x
			sentiment += x
		end
		sentiment *= T.BAND_GAIN * s.ampScale
		s.sentiment = sentiment

		-- ── Participant flows ────────────────────────────────────────────
		-- Everything here is ORDER FLOW, in units where 1.0 is a big order.
		-- Nothing here is a price; price is what happens to flow when it meets
		-- a book, further down.

		-- the background crowd, bidding toward the band level
		local extRef = T.EXTENSION_REF * s.ampScale
		local gap = (F + sentiment) - L
		local flow = T.SENTIMENT_GAIN * (gap / extRef)

		-- momentum: they chase what has been happening for MOMENTUM_MEMORY
		local momNorm = math.clamp(s.mom / s.momRef, -T.MOM_CLAMP, T.MOM_CLAMP)
		flow += MOMENTUM_GAIN * trend * momNorm

		-- value: they fade extension away from FAIR, not from the band level,
		-- and only once it is past the deadband. This is the force that ends
		-- trends, and the reason the end of a trend arrives when the trend has
		-- gone too far rather than when a clock says so.
		local dev = L - F
		local stretch = math.max(math.abs(dev) - s.devRef, 0) / extRef
		flow -= (VALUE_GAIN / math.max(trend, 0.2) ^ 0.6) * sign(dev) * stretch

		-- ── Level memory ─────────────────────────────────────────────────
		local tol = LEVEL_TOLERANCE * s.ampScale
		local push = sign(momNorm)
		for _, lvl in ipairs(s.levels) do
			local d = L - lvl.p
			if lvl.side == 0 then
				lvl.side = sign(d)
			end
			if math.abs(d) <= tol then
				-- inside the zone: whoever is defending this price leans
				-- against whichever way it is being pushed. Proximity-weighted
				-- and hit-weighted, because a level that held twice is a level
				-- more people are watching.
				local prox = 1 - math.abs(d) / tol
				local weight = math.min(1 + 0.35 * (lvl.hits - 1), 2)
				flow -= LEVEL_DEFEND * prox * weight * push
			elseif sign(d) ~= lvl.side and lvl.side ~= 0 then
				-- broken: the orders resting the other side of it get taken,
				-- which is flow IN the break direction.
				s.breakFlow += LEVEL_BREAK * sign(d)
				lvl.side = sign(d)
				s.breaks += 1
				table.insert(s.pendingBreaks, { p = lvl.p, dir = sign(d), expires = now + T.FAIL_BREAK_WINDOW })
			end
		end

		-- did any recent break fail? (price closed back inside the level)
		for k = #s.pendingBreaks, 1, -1 do
			local pb = s.pendingBreaks[k]
			if (L - pb.p) * pb.dir < -tol then
				s.failedBreaks += 1
				table.remove(s.pendingBreaks, k)
			elseif now >= pb.expires then
				table.remove(s.pendingBreaks, k)
			end
		end

		-- ── Stop cascades ────────────────────────────────────────────────
		local ref = ringLookback(s, now, STOP_WINDOW)
		local windowMove = L - ref
		if s.stopCooldown <= 0 and math.abs(windowMove) > STOP_TRIGGER * s.ampScale then
			s.stopFlow = STOP_FLOW * sign(windowMove) * (0.7 + 0.6 * self.rng:NextNumber()) * volMult
			s.stopCooldown = STOP_COOLDOWN
		end
		s.stopCooldown -= dt
		flow += s.stopFlow
		flow += s.breakFlow

		-- ── Liquidity and impact ─────────────────────────────────────────
		-- The book thins as recent volatility rises, so the SAME flow moves
		-- price further exactly when the market is already moving. This is the
		-- single line that turns a push into an acceleration.
		local volNorm = s.recentVol / s.momRef
		local liq = math.max(LIQUIDITY_FLOOR, 1 / (1 + LIQUIDITY_FADE * math.max(volNorm - T.LIQ_THRESHOLD, 0)))
		local dL = flow * (IMPACT / liq) * dt

		-- arbitrage/market-making closing the gap to fair value: no deadband,
		-- always on, and the reason a repriced fair value is eventually paid.
		dL += FAIR_VALUE_PULL * (F - L) * dt

		-- a burst being absorbed (see BURST_RAMP). Counted as flow, so it lights
		-- up excitement and can trip stops the way a real air pocket does.
		if s.burstLeft ~= 0 then
			local d = s.burstRate * dt
			if math.abs(d) >= math.abs(s.burstLeft) then
				d = s.burstLeft
				s.burstLeft, s.burstRate = 0, 0
			else
				s.burstLeft -= d
			end
			dL += d
		end

		-- The book's depth and the excitement term listen to FLOW, not to the
		-- texture added next. Measured, feeding the noise into them was a loop:
		-- at 6 Hz the noise alone reads as ~3x normal speed, so the book thinned
		-- permanently, impact tripled and the 40-second pendulum came back.
		local signalPerSec = dL / dt

		-- microstructure texture
		dL += T.NOISE_SIGMA * s.ampScale * heat * intraday * volMult * math.sqrt(dt) * self:_normal()

		dL = math.clamp(dL, -T.RET_CLAMP, T.RET_CLAMP)

		local newL = L + dL
		s.price = math.max(s.tickSize, math.exp(newL))
		local perSec = dL / dt
		s.lastRet = perSec

		-- ── Memory updates ───────────────────────────────────────────────
		local aMom = math.min(dt / MOMENTUM_MEMORY, 1)
		s.mom += (perSec - s.mom) * aMom
		local aVol = math.min(dt / T.VOL_MEMORY, 1)
		s.recentVol += (math.abs(signalPerSec) - s.recentVol) * aVol

		-- Self-exciting volatility: a big move raises the intensity of the next
		-- one, decaying back. THRESHOLD is what makes it listen to events
		-- rather than to the weather, and the gain is expressed on the decay's
		-- own clock so the two are retunable independently without the loop
		-- running away (it did; see TUNING).
		s.excite = 1 + (s.excite - 1) * EXCITE_DECAY ^ dt
		local surprise = math.max(math.abs(signalPerSec) / s.momRef - T.EXCITE_THRESHOLD, 0)
		s.excite += EXCITE_GAIN * surprise * (1 - EXCITE_DECAY) * dt
		s.excite = math.clamp(s.excite, 1, EXCITE_MAX)

		s.stopFlow *= math.exp(-dt / T.STOP_FLOW_TAU)
		s.breakFlow *= math.exp(-dt / T.BREAK_FLOW_TAU)

		ringPush(s, now, newL)

		-- ── Swing detection (this is where levels come from) ──────────────
		local rev = T.LEVEL_SWING_REVERSAL * s.ampScale
		if newL > s.swingHi then
			s.swingHi = newL
		end
		if newL < s.swingLo then
			s.swingLo = newL
		end
		if s.swingDir >= 0 and (s.swingHi - newL) > rev then
			self:_addLevel(s, s.swingHi)
			s.swingDir = -1
			s.swingLo = newL
		elseif s.swingDir <= 0 and (newL - s.swingLo) > rev then
			self:_addLevel(s, s.swingLo)
			s.swingDir = 1
			s.swingHi = newL
		end

		hot += s.excite
		if liq <= LIQUIDITY_FLOOR * 1.05 then
			panic += 1
		end
	end

	-- ── Bursts: and sometimes things just happen ─────────────────────────
	-- Market-wide rate, one random asset per burst. Per-asset rates would make
	-- WOLF forty events a minute across ten charts, which is not "sometimes".
	local perMin = diff.burstsPerMin or 1.2
	if perMin > 0 and #self.state > 0 then
		self.burstTimer -= dt
		if self.burstTimer <= 0 then
			-- exponential waiting time, so bursts clump the way real ones do
			self.burstTimer = -math.log(math.max(self.rng:NextNumber(), 1e-9)) * (60 / perMin)

			--[[
				WHICH asset gets it is weighted, not uniform.

				`burstWeight` on an asset (default 1) is how often bursts pick
				it; `burstMult` (default 1) is how hard. Both exist for the
				shady tickers, whose whole shape is "nothing, nothing, nothing,
				VERTICAL": they carry a very low background `volatility` so the
				tape is flat, and a large burst weight and multiplier so that
				when something does happen it is the only thing that has
				happened all day.

				The market-wide RATE is untouched, so this redistributes bursts
				rather than adding them. Ten honest assets do not start
				convulsing because two shady ones were added.
			]]
			local total = 0
			for _, a in ipairs(self.assets) do total += (a.burstWeight or 1) end
			local roll = self.rng:NextNumber() * total
			local idx, acc = #self.state, 0
			for i, a in ipairs(self.assets) do
				acc += (a.burstWeight or 1)
				if roll <= acc then idx = i break end
			end

			local s = self.state[idx]
			local aDef = self.assets[idx]
			local size = (diff.burstSize or 0.016) * VOL_GAIN * s.ampScale
				* (aDef.burstMult or 1) * (0.45 + self.rng:NextNumber() * 1.1)
			-- `burstUp` (default T.BURST_UP_CHANCE = 0.48) lets an asset lean.
			-- The shady tickers lean UP: that lean, and not a steady drift, is
			-- where their edge comes from. A drift would draw the straight
			-- diagonal line the owner already objected to; a biased coin flip
			-- on a big lumpy move is the same expected value with the right
			-- SHAPE, and the right feeling.
			local upChance = tonumber(aDef.burstUp) or T.BURST_UP_CHANCE
			local dir = (self.rng:NextNumber() < upChance) and 1 or -1
			s.burstLeft += dir * size
			-- `burstRamp` is how long the move takes to arrive. Shorter is
			-- more vertical; the shady tickers use about a candle and a half.
			s.burstRate = s.burstLeft / math.max(tonumber(aDef.burstRamp) or T.BURST_RAMP, 1e-3)

			--[[
				`burstPermanence` (default 0) is how much of a burst is REAL.

				By default a burst is a liquidity event and not information, so
				it does not touch fair value and FAIR_VALUE_PULL drags the
				whole spike back out again. That is right for the honest
				assets: an air pocket is not news.

				It is wrong for the shady ones. Measured before this existed,
				NRML had the most violent candles in the game and a mean day
				change of +0.23% — every vertical came straight back, so there
				was nothing to be right or wrong ABOUT. Moving part of the
				burst into fair value is what makes the spike stick, and a
				spike that sticks is the whole proposition: the shell company
				really did just revalue, in whichever direction it felt like.
			]]
			local perm = tonumber(aDef.burstPermanence) or 0
			if perm > 0 then
				s.fair = math.max(1e-6, s.fair * math.exp(dir * size * perm))
			end
			-- a burst is a liquidity event, not information: it does NOT move
			-- fair value. It does light up excitement and it will trip stops,
			-- which is how one burst becomes a cascade.
			s.excite = math.clamp(s.excite + EXCITE_GAIN * 0.5, 1, EXCITE_MAX)
		end
	end

	-- ── Regime: a NAME for what already happened ─────────────────────────
	self.regimeHold -= dt
	if self.regimeHold <= 0 then
		local n = math.max(#self.state, 1)
		local avg = hot / n
		local thin = panic / n
		if thin > 0.30 or avg > 2.6 then
			self.regime = "PANIC"
		elseif avg > 1.7 then
			self.regime = "CHOPPY"
		elseif avg > 1.2 then
			self.regime = "NORMAL"
		else
			self.regime = "CALM"
		end
	end
end

--[[
	Current prices, rounded to each asset's OWN tick size.

	This used to round everything to two decimals. DOGZ trades near $0.42, so a
	cent is a 2.4% step: its chart came out as flat stair-steps, the single most
	visible bug in the build, and no amount of simulation quality survives being
	quantised to three distinct candle bodies. Every asset in Config.ASSETS
	carries a tickSize now (DOGZ 0.0001, AERO/MOON 0.001, the rest 0.01). Round
	to that, and never to a constant.
]]
function MarketModel:prices(): { number }
	local out = table.create(#self.state)
	for i, s in ipairs(self.state) do
		local tick = s.tickSize
		out[i] = math.floor(s.price / tick + 0.5) * tick
	end
	return out
end

function MarketModel:dayChangePct(): { number }
	local out = table.create(#self.state)
	for i, s in ipairs(self.state) do
		out[i] = (s.price - s.open) / math.max(s.open, 1e-6) * 100
	end
	return out
end

--[[
	What is this asset's structure doing right now?

	SERVER ONLY, AND DELIBERATELY SO. Do not put this in the MarketTick or
	MarketInit payload. It is the state of the forces — where fair value is, how
	stretched price is from it, which way the crowd is leaning, where the
	remembered levels sit. A client holding this is a client that can see the
	answer to the question the game is asking. It exists for debugging, for
	tuning runs, and as the honest hook a future "Chart Indicators" shop item
	could expose a deliberately partial view of.
]]
function MarketModel:structureOf(assetIndex: number)
	local s = self.state[assetIndex]
	if not s then
		return nil
	end
	local L = math.log(s.price)
	local F = math.log(s.fair) + s.fairShock
	local levels = {}
	for _, lvl in ipairs(s.levels) do
		table.insert(levels, { price = math.exp(lvl.p), hits = lvl.hits, above = lvl.side > 0 })
	end
	return {
		price = s.price,
		fair = math.exp(F),
		deviation = L - F, -- log-space, + = price above fair
		deviationUnits = (L - F) / s.devRef, -- in deadbands; >1 means value traders are active
		sentiment = s.sentiment, -- summed band level, log offset from fair
		momentum = s.mom / s.momRef,
		excitement = s.excite,
		liquidity = math.max(
			LIQUIDITY_FLOOR,
			1 / (1 + LIQUIDITY_FADE * math.max(s.recentVol / s.momRef - T.LIQ_THRESHOLD, 0))
		),
		stopFlow = s.stopFlow,
		breakFlow = s.breakFlow,
		levels = levels,
		breaks = s.breaks,
		failedBreaks = s.failedBreaks,
		progress = self:progress(),
	}
end

-- Kept under the old name so command-bar habits and any tuning script that
-- predates the rewrite still resolve. There are no patterns any more — see the
-- header, and please do not add any.
function MarketModel:patternOf(assetIndex: number)
	return self:structureOf(assetIndex)
end

function MarketModel:debug(): string
	local parts = {}
	for i, a in ipairs(self.assets) do
		local s = self.state[i]
		local dev = (math.log(s.price) - math.log(s.fair)) / s.devRef
		table.insert(parts, string.format("%s %.4f (x%.2f dev %+.1f)", a.id, s.price, s.excite, dev))
	end
	return string.format("[%s] %s", self.regime, table.concat(parts, "  "))
end

return MarketModel
