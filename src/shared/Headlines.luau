--!strict
--[[
	Headlines — the prose half of the information layer.

	WHY THIS FILE EXISTS, AND WHY IT IS NOT IN CONFIG

	Config owns NUMBERS: the signal ratio, the lead time, the posting interval,
	the source weights. Those are tuning dials and they have to stay readable.
	This file owns WORDS, and words come in volume — a feed of 43 posts repeats
	inside two days and the moment a player recognises a headline they stop
	reading it, which kills the only layer of the game that gives DIRECTION.
	So the pools live here and Config stays a page of dials.

	Config.NEWS_SIGNAL / Config.NEWS_NOISE are now SUPERSEDED by this file and
	nothing reads them. They are safe to delete from Config in a lane that owns
	it (see docs/NIGHT_LOG.md).

	THE FOUR RULES THESE POOLS HAVE TO OBEY

	1. NOISE MOVES NOTHING, EVER. Config.NEWS_SIGNAL_RATIO (45%) of posts carry
	   an `effects` table; the rest carry none and never will. If every post
	   pays, the feed is a button that prints money and reading it stops being a
	   skill (DESIGN.md 5). Do not "fix" a noise entry by giving it effects.

	2. NOISE HAS TO BE CONFUSABLE WITH SIGNAL. This is the part that is easy to
	   get wrong. If every LCT signal names a company and every LCT noise post
	   is about a conference, the player learns one rule and the ratio stops
	   mattering. So a good third of the noise here names a real ticker and
	   sounds like it means something — a routine filing, a logo vote, a lease
	   renewal. Those are the entries doing the actual work.

	3. EVERY ASSET GETS REAL COVERAGE. All ten of Config.ASSETS, not just the
	   five that shipped first. An asset nobody ever writes about is an asset
	   nobody can trade with an opinion.

	4. THE VOICES STAY SEPARATE (Config.NEWS_SOURCES):
	      LCT        a straight newswire. ALL CAPS, factual, no jokes.
	      TRAMP      @DonnyJTramp. Bombastic, short sentences, capitalised
	                 emphasis, absolutely certain, frequently about himself.
	      MEMES      @TradingMemes. Lowercase, unhinged, and ALWAYS NOISE.
	                 Its Config `credibility` is a deliberate lie. There are no
	                 MEMES entries in SIGNAL and there must never be any.

	TONE: deadpan (docs/DESIGN_SYSTEM.md 8). The situation is absurd; the
	writing takes it completely seriously. PG-13 — money, ego and chaos, never
	drugs, sex or profanity.

	BANNED, anywhere a player can see it: bet, wager, gamble, jackpot, spin,
	casino. Roblox policy, DESIGN.md 10a. Grep before committing.

	MAGNITUDES: `effects` values are plain fractions applied to the named asset
	after Config.NEWS_LEAD_TIME, and Market multiplies by that asset's
	newsSensitivity on the way in. The convention inherited from the original
	pool is that the raw number already leans with the asset's character, so
	AERO and DOGZ carry 0.05-0.10, the majors carry 0.02-0.05, and BRIK — which
	is boring on purpose — carries 0.012-0.028. GOLD has a NEGATIVE beta and is
	written as the hedge: it goes up when the risk assets go down.
]]

local Headlines = {}

export type Post = {
	src: string,
	text: string,
	effects: { [string]: number }?,
}

-- ─────────────────────────────────────────────────────────────────────
-- SIGNAL — these move the market.
-- ─────────────────────────────────────────────────────────────────────
Headlines.SIGNAL = {
	-- ── LCT · macro ──────────────────────────────────────────────────
	-- The multi-asset entries. A rate cut lifts the risk end of the board and
	-- takes GOLD down with it; a scare does the reverse. These are the posts
	-- that teach a player what GOLD is FOR.
	{ src = "LCT", text = "BREAKING: CENTRAL BANK SIGNALS EMERGENCY RATE CUT", effects = { BTC = 0.030, STONK = 0.022, DOGZ = 0.048, GOLD = -0.012 } },
	{ src = "LCT", text = "BREAKING: CENTRAL BANK RAISES RATES WITHOUT WARNING", effects = { BTC = -0.032, STONK = -0.024, DOGZ = -0.052, GOLD = 0.018 } },
	{ src = "LCT", text = "CENTRAL BANK HOLDS. STATEMENT DESCRIBED AS HAWKISH", effects = { STONK = -0.018, BRIK = -0.012, GOLD = 0.010 } },
	{ src = "LCT", text = "BREAKING: INFLATION PRINT COMES IN FAR ABOVE FORECAST", effects = { GOLD = 0.028, OIL = 0.030, STONK = -0.020, BRIK = -0.016 } },
	{ src = "LCT", text = "INFLATION COOLS FOR A THIRD STRAIGHT MONTH", effects = { STONK = 0.024, BTC = 0.026, BRIK = 0.018, GOLD = -0.014 } },
	{ src = "LCT", text = "RISK APPETITE RETURNS AS FUNDS ROTATE OUT OF SAFETY", effects = { BTC = 0.028, BNN = 0.036, AERO = 0.052, GOLD = -0.020 } },
	{ src = "LCT", text = "FUNDS ROTATE INTO SAFETY AS THE VOLATILITY GAUGE SPIKES", effects = { GOLD = 0.026, BRIK = 0.014, BTC = -0.030, DOGZ = -0.055 } },
	{ src = "LCT", text = "BREAKING: THE STREET'S LARGEST LENDER HALTS WITHDRAWALS", effects = { STONK = -0.034, BTC = -0.038, GOLD = 0.030, BRIK = -0.014 } },
	{ src = "LCT", text = "BREAKING: GOVERNMENT ANNOUNCES INFRASTRUCTURE PACKAGE", effects = { BRIK = 0.026, OIL = 0.028, VOLT = 0.030 } },
	{ src = "LCT", text = "CURRENCY MARKETS SEIZE UP AS THE RESERVE BANK INTERVENES", effects = { GOLD = 0.024, BTC = 0.022, STONK = -0.018 } },
	{ src = "LCT", text = "BREAKING: SHIPPING LANE CLOSED, GLOBAL FREIGHT REROUTED", effects = { OIL = 0.042, VOLT = -0.022, BRIK = -0.010 } },
	{ src = "LCT", text = "BREAKING: TARIFFS ANNOUNCED ON INDUSTRIAL IMPORTS", effects = { VOLT = -0.034, BRIK = -0.014, OIL = 0.018, GOLD = 0.014 } },
	{ src = "LCT", text = "CONSUMER CONFIDENCE FALLS TO A THREE-YEAR LOW", effects = { BNN = -0.040, STONK = -0.020, GOLD = 0.012 } },
	{ src = "LCT", text = "EMPLOYMENT DATA COMES IN STRONGER THAN EXPECTED", effects = { STONK = 0.022, BRIK = 0.016, GOLD = -0.016 } },
	{ src = "LCT", text = "BREAKING: REGULATOR PROPOSES A SWEEPING MARKET REFORM BILL", effects = { BTC = -0.030, DOGZ = -0.062, AERO = -0.048, BRIK = 0.010 } },
	{ src = "LCT", text = "PENSION FUNDS CONFIRMED TO BE BUYING THE DECLINE", effects = { STONK = 0.020, BRIK = 0.018, BNN = 0.030 } },
	{ src = "LCT", text = "BREAKING: THE POWER GRID IS DOWN ACROSS THREE STATES", effects = { OIL = 0.034, VOLT = 0.028, BTC = -0.026, GOLD = 0.014 } },
	{ src = "LCT", text = "A MAJOR FUND IS REPORTED TO BE UNWINDING EVERYTHING", effects = { BNN = -0.042, AERO = -0.058, DOGZ = -0.062, GOLD = 0.020 } },
	{ src = "LCT", text = "BREAKING: TREATY SIGNED, HOSTILITIES FORMALLY ENDED", effects = { GOLD = -0.028, OIL = -0.036, STONK = 0.026, BTC = 0.020 } },
	{ src = "LCT", text = "BREAKING: BORDER INCIDENT CONFIRMED, TALKS SUSPENDED", effects = { GOLD = 0.032, OIL = 0.038, STONK = -0.024, BNN = -0.030 } },

	-- ── LCT · BTC ────────────────────────────────────────────────────
	{ src = "LCT", text = "BREAKING: REGULATORS OPEN PROBE INTO CRYPTO EXCHANGES", effects = { BTC = -0.042, DOGZ = -0.072, GOLD = 0.016 } },
	{ src = "LCT", text = "BREAKING: A SOVEREIGN WEALTH FUND HAS BOUGHT BITCOIN", effects = { BTC = 0.044, DOGZ = 0.050 } },
	{ src = "LCT", text = "BREAKING: THE SECOND LARGEST EXCHANGE HALTS CRYPTO TRADING", effects = { BTC = -0.040, DOGZ = -0.075 } },
	{ src = "LCT", text = "MINING DIFFICULTY HITS A RECORD HIGH", effects = { BTC = 0.024 } },
	{ src = "LCT", text = "BREAKING: PAYMENT NETWORK WILL SETTLE IN BITCOIN NEXT MONTH", effects = { BTC = 0.038, STONK = 0.014 } },
	{ src = "LCT", text = "A WALLET DORMANT SINCE 2011 HAS MOVED ITS ENTIRE BALANCE", effects = { BTC = -0.030, GOLD = 0.010 } },
	{ src = "LCT", text = "CENTRAL BANK GOVERNOR CALLS BITCOIN 'A CURIOSITY'", effects = { BTC = -0.026 } },
	{ src = "LCT", text = "CRYPTO CUSTODY FIRM PASSES ITS FIRST FULL AUDIT", effects = { BTC = 0.028, DOGZ = 0.042 } },

	-- ── LCT · GOLD ───────────────────────────────────────────────────
	{ src = "LCT", text = "BREAKING: GOLD RESERVES REVISED SHARPLY DOWNWARD", effects = { GOLD = 0.034 } },
	{ src = "LCT", text = "BREAKING: A CENTRAL BANK IS BUYING GOLD AGAIN", effects = { GOLD = 0.030, BTC = -0.012 } },
	{ src = "LCT", text = "VAULT AUDIT FINDS EVERY BAR PRESENT AND CORRECT", effects = { GOLD = -0.016, STONK = 0.012 } },
	{ src = "LCT", text = "BREAKING: A NEW GOLD DEPOSIT IS CONFIRMED IN THE NORTH FIELD", effects = { GOLD = -0.022, MOON = 0.055 } },
	{ src = "LCT", text = "BULLION DEALERS REPORT QUEUES AROUND THE BLOCK", effects = { GOLD = 0.026, STONK = -0.014 } },
	{ src = "LCT", text = "GOLD IMPORT DUTY CUT TO ZERO", effects = { GOLD = 0.020 } },
	{ src = "LCT", text = "BREAKING: REFINERS CANNOT SOURCE BARS AT ANY PRICE", effects = { GOLD = 0.032, BTC = 0.016 } },

	-- ── LCT · OIL ────────────────────────────────────────────────────
	{ src = "LCT", text = "BREAKING: PIPELINE SHUTDOWN CONFIRMED OVERNIGHT", effects = { OIL = 0.048, GOLD = 0.014 } },
	{ src = "LCT", text = "BREAKING: A MAJOR FUND LIQUIDATES ITS ENTIRE OIL BOOK", effects = { OIL = -0.040 } },
	{ src = "LCT", text = "BREAKING: PRODUCERS AGREE TO CUT OUTPUT", effects = { OIL = 0.044, VOLT = 0.018 } },
	{ src = "LCT", text = "BREAKING: PRODUCERS FAIL TO AGREE AND OPEN THE TAPS", effects = { OIL = -0.046, VOLT = -0.016 } },
	{ src = "LCT", text = "A STRATEGIC RESERVE RELEASE HAS BEEN ORDERED", effects = { OIL = -0.038, BRIK = 0.010 } },
	{ src = "LCT", text = "REFINERY FIRE CONTAINED. OUTPUT OFFLINE FOR WEEKS", effects = { OIL = 0.040 } },
	{ src = "LCT", text = "TANKER AGROUND. THE CHANNEL IS BLOCKED BOTH WAYS", effects = { OIL = 0.036, BRIK = -0.010 } },
	{ src = "LCT", text = "A MILD WINTER FORECAST CUTS THE HEATING DEMAND OUTLOOK", effects = { OIL = -0.030 } },

	-- ── LCT · BNN (Bananacorp) ───────────────────────────────────────
	{ src = "LCT", text = "BREAKING: BANANACORP RECALLS ITS ENTIRE PRODUCT LINE", effects = { BNN = -0.062 } },
	{ src = "LCT", text = "BREAKING: BANANACORP ANNOUNCES A SURPRISE BUYBACK", effects = { BNN = 0.058 } },
	{ src = "LCT", text = "BANANACORP NAMES A NEW CHIEF EXECUTIVE. HE IS 24", effects = { BNN = -0.044 } },
	{ src = "LCT", text = "BREAKING: BANANACORP BOARD REJECTS A TAKEOVER APPROACH", effects = { BNN = 0.050, STONK = 0.014 } },
	{ src = "LCT", text = "BANANACORP WAREHOUSE FIRE DESTROYS A QUARTER OF STOCK", effects = { BNN = -0.056 } },
	{ src = "LCT", text = "BREAKING: BANANACORP ADDED TO A MAJOR INDEX", effects = { BNN = 0.060, STONK = 0.012 } },
	{ src = "LCT", text = "BANANACORP RETAIL HOLDERS NOW OUTNUMBER INSTITUTIONS", effects = { BNN = 0.038 } },
	{ src = "LCT", text = "BANANACORP DELAYS ITS ANNUAL REPORT BY SIX WEEKS", effects = { BNN = -0.048, STONK = -0.012 } },
	{ src = "LCT", text = "BREAKING: BANANACORP SIGNS A NATIONAL SUPPLY CONTRACT", effects = { BNN = 0.054 } },

	-- ── LCT · STONK (Stonk Ind.) ─────────────────────────────────────
	{ src = "LCT", text = "BREAKING: STONK IND. POSTS A RECORD QUARTER", effects = { STONK = 0.038 } },
	{ src = "LCT", text = "BREAKING: STONK IND. AUDITOR RESIGNS WITHOUT COMMENT", effects = { STONK = -0.045 } },
	{ src = "LCT", text = "STONK IND. CONFIRMS IT WILL NOT DESCRIBE WHAT IT DOES", effects = { STONK = -0.026 } },
	{ src = "LCT", text = "BREAKING: STONK IND. ANNOUNCES A THREE-FOR-ONE SPLIT", effects = { STONK = 0.032, BNN = 0.014 } },
	{ src = "LCT", text = "STONK IND. RAISES GUIDANCE FOR A THIRD TIME THIS YEAR", effects = { STONK = 0.034 } },
	{ src = "LCT", text = "BREAKING: STONK IND. UNDER INVESTIGATION OVER ACCOUNTING", effects = { STONK = -0.042, GOLD = 0.012 } },
	{ src = "LCT", text = "STONK IND. CHIEF EXECUTIVE SELLS A THIRD OF HIS HOLDING", effects = { STONK = -0.036 } },
	{ src = "LCT", text = "STONK IND. OPENS A SECOND HEADQUARTERS. NOBODY ASKED WHY", effects = { STONK = -0.018, BRIK = 0.014 } },

	-- ── LCT · AERO (Aerotyne Intl., a garage in Dubuque) ─────────────
	{ src = "LCT", text = "BREAKING: THE AEROTYNE PATENT FILING IS CONFIRMED GENUINE", effects = { AERO = 0.075 } },
	{ src = "LCT", text = "BREAKING: AEROTYNE OPERATES FROM A RESIDENTIAL GARAGE", effects = { AERO = -0.082 } },
	{ src = "LCT", text = "AEROTYNE ANNOUNCES A CONTRACT WITH AN UNNAMED CUSTOMER", effects = { AERO = 0.068 } },
	{ src = "LCT", text = "BREAKING: THE AEROTYNE FILING LISTS ONE EMPLOYEE", effects = { AERO = -0.070 } },
	{ src = "LCT", text = "AEROTYNE MOVES OUT OF THE GARAGE AND INTO AN OFFICE", effects = { AERO = 0.062, BRIK = 0.010 } },
	{ src = "LCT", text = "BREAKING: AEROTYNE RADAR PROTOTYPE PASSES FIELD TESTING", effects = { AERO = 0.080, VOLT = 0.014 } },
	{ src = "LCT", text = "THE AEROTYNE ANNUAL MEETING WAS HELD IN A PARKING LOT", effects = { AERO = -0.058 } },
	{ src = "LCT", text = "BREAKING: A LISTED DEFENCE FIRM TAKES A STAKE IN AEROTYNE", effects = { AERO = 0.090 } },
	{ src = "LCT", text = "AEROTYNE REVENUE FOR THE YEAR: ELEVEN THOUSAND DOLLARS", effects = { AERO = -0.076 } },

	-- ── LCT · DOGZ (Dogz Coin) ───────────────────────────────────────
	{ src = "LCT", text = "BREAKING: DOGZ COIN LISTED ON A MAJOR EXCHANGE", effects = { DOGZ = 0.095, BTC = 0.014 } },
	{ src = "LCT", text = "BREAKING: DOGZ COIN DELISTED BY A MAJOR EXCHANGE", effects = { DOGZ = -0.100, BTC = -0.012 } },
	{ src = "LCT", text = "DOGZ COIN DEVELOPERS HAVE NOT SHIPPED CODE IN NINE MONTHS", effects = { DOGZ = -0.080 } },
	{ src = "LCT", text = "A PAYMENT PROCESSOR WILL ACCEPT DOGZ COIN AT CHECKOUT", effects = { DOGZ = 0.085 } },
	{ src = "LCT", text = "BREAKING: THE DOGZ COIN SUPPLY CAP IS REMOVED BY VOTE", effects = { DOGZ = -0.090 } },
	{ src = "LCT", text = "THE DOGZ COIN FOUNDATION ANNOUNCES A CHARITY DRIVE", effects = { DOGZ = 0.070 } },
	{ src = "LCT", text = "BREAKING: TAX AUTHORITY CLASSIFIES DOGZ COIN AS PROPERTY", effects = { DOGZ = -0.060, BTC = -0.018 } },
	{ src = "LCT", text = "BREAKING: A SINGLE WALLET NOW HOLDS 40% OF DOGZ COIN", effects = { DOGZ = -0.078 } },

	-- ── LCT · MOON (Moonshot Mining, has found nothing) ──────────────
	{ src = "LCT", text = "BREAKING: MOONSHOT MINING ANNOUNCES A FIND", effects = { MOON = 0.068, GOLD = 0.012 } },
	{ src = "LCT", text = "BREAKING: MOONSHOT MINING CORE SAMPLES COME BACK EMPTY", effects = { MOON = -0.072 } },
	{ src = "LCT", text = "MOONSHOT MINING RAISES CAPITAL AT A STEEP DISCOUNT", effects = { MOON = -0.056 } },
	{ src = "LCT", text = "MOONSHOT MINING SECURES A DRILLING LICENCE", effects = { MOON = 0.058 } },
	{ src = "LCT", text = "BREAKING: A MOONSHOT SURVEY EXTENDS THE ORE BODY", effects = { MOON = 0.065, GOLD = 0.010 } },
	{ src = "LCT", text = "MOONSHOT MINING SUSPENDS WORK PENDING A PERMIT REVIEW", effects = { MOON = -0.062 } },
	{ src = "LCT", text = "MOONSHOT MINING CONFIRMS IT HAS STILL FOUND NOTHING", effects = { MOON = -0.048 } },
	{ src = "LCT", text = "BREAKING: MOONSHOT MINING SITE FLOODED, PUMPS INBOUND", effects = { MOON = -0.066, OIL = 0.012 } },

	-- ── LCT · VOLT (Voltaic Motors, deliveries next quarter) ─────────
	{ src = "LCT", text = "BREAKING: VOLTAIC MOTORS DELAYS DELIVERIES AGAIN", effects = { VOLT = -0.046, MOON = -0.014 } },
	{ src = "LCT", text = "BREAKING: VOLTAIC MOTORS BEGINS DELIVERIES AHEAD OF SCHEDULE", effects = { VOLT = 0.050 } },
	{ src = "LCT", text = "VOLTAIC MOTORS RECALLS EVERY VEHICLE BUILT THIS YEAR", effects = { VOLT = -0.052 } },
	{ src = "LCT", text = "BREAKING: VOLTAIC MOTORS OPENS ITS THIRD PLANT", effects = { VOLT = 0.042, BRIK = 0.012 } },
	{ src = "LCT", text = "THE VOLTAIC MOTORS ORDER BOOK IS REPORTED AT A RECORD", effects = { VOLT = 0.044 } },
	{ src = "LCT", text = "VOLTAIC MOTORS CHIEF ENGINEER RESIGNS MID-QUARTER", effects = { VOLT = -0.040 } },
	{ src = "LCT", text = "BREAKING: A BATTERY SUPPLY DEAL IS SIGNED FOR VOLTAIC MOTORS", effects = { VOLT = 0.038, MOON = 0.040 } },
	{ src = "LCT", text = "VOLTAIC MOTORS CUTS PRICES ACROSS THE ENTIRE RANGE", effects = { VOLT = -0.036, OIL = -0.014 } },

	-- ── LCT · BRIK (Brickhouse Rlty, boring and profitable) ──────────
	{ src = "LCT", text = "BREAKING: BRICKHOUSE REALTY RAISES ITS DIVIDEND", effects = { BRIK = 0.022 } },
	{ src = "LCT", text = "BRICKHOUSE REALTY CUTS ITS DIVIDEND FOR THE FIRST TIME", effects = { BRIK = -0.026 } },
	{ src = "LCT", text = "BREAKING: BRICKHOUSE REALTY SELLS ITS DOWNTOWN PORTFOLIO", effects = { BRIK = 0.024 } },
	{ src = "LCT", text = "BRICKHOUSE REALTY OCCUPANCY FALLS BELOW EIGHTY PERCENT", effects = { BRIK = -0.024 } },
	{ src = "LCT", text = "BRICKHOUSE REALTY REFINANCES AT A LOWER RATE", effects = { BRIK = 0.020 } },
	{ src = "LCT", text = "BREAKING: A TENANT DEFAULT HITS BRICKHOUSE REALTY INCOME", effects = { BRIK = -0.028 } },
	{ src = "LCT", text = "BRICKHOUSE REALTY REPORTS A QUARTER IN LINE WITH THE LAST", effects = { BRIK = 0.012 } },
	{ src = "LCT", text = "BREAKING: BRICKHOUSE REALTY IS ADDED TO THE INCOME INDEX", effects = { BRIK = 0.026, STONK = 0.010 } },

	-- ── TRAMP · macro ────────────────────────────────────────────────
	-- He is never uncertain and he is frequently the story. The market moves
	-- because he said it, which is either satire or reporting.
	{ src = "TRAMP", text = "I'm feeling very bullish today. Very, very bullish.", effects = { BTC = 0.024, STONK = 0.018, BNN = 0.030 } },
	{ src = "TRAMP", text = "I'm feeling bearish today. Don't ask me why.", effects = { BTC = -0.022, STONK = -0.016, BNN = -0.028 } },
	{ src = "TRAMP", text = "Rates are coming DOWN. I have spoken to the man myself.", effects = { BTC = 0.028, STONK = 0.024, GOLD = -0.014 } },
	{ src = "TRAMP", text = "They are raising rates to hurt me personally. Disgraceful!", effects = { STONK = -0.026, BTC = -0.028, GOLD = 0.016 } },
	{ src = "TRAMP", text = "Sell everything. Then buy it back cheaper. It's very easy.", effects = { STONK = -0.022, BNN = -0.034, GOLD = 0.014 } },
	{ src = "TRAMP", text = "The world is a very dangerous place right now. Very dangerous.", effects = { GOLD = 0.028, OIL = 0.026, STONK = -0.020 } },
	{ src = "TRAMP", text = "Everything is calm. Perfectly calm. I handled it personally.", effects = { GOLD = -0.024, BTC = 0.022, STONK = 0.018 } },

	-- ── TRAMP · per asset ────────────────────────────────────────────
	{ src = "TRAMP", text = "The banks are FINISHED. Everyone knows it. Sad!", effects = { STONK = -0.030, GOLD = 0.020 } },
	{ src = "TRAMP", text = "Stonk Industries is the greatest company nobody understands.", effects = { STONK = 0.032 } },
	{ src = "TRAMP", text = "I asked Stonk what they make. They would not tell me.", effects = { STONK = -0.034 } },
	{ src = "TRAMP", text = "Stonk sent me a hat. Fantastic hat. I am buying the stock.", effects = { STONK = 0.028 } },

	{ src = "TRAMP", text = "Digital money is a scam run by very stupid people.", effects = { BTC = -0.036 } },
	{ src = "TRAMP", text = "I am told bitcoin is going to the moon. I happen to agree.", effects = { BTC = 0.038, DOGZ = 0.042 } },
	{ src = "TRAMP", text = "The crypto people keep calling my office. Something is up.", effects = { BTC = 0.030 } },
	{ src = "TRAMP", text = "Frankly, digital money has had it. Everyone says so. Sad!", effects = { BTC = -0.032, DOGZ = -0.056 } },

	{ src = "TRAMP", text = "Gold is the only REAL money. Always has been.", effects = { GOLD = 0.026 } },
	{ src = "TRAMP", text = "I have a vault. It is completely full. That is all I will say.", effects = { GOLD = 0.024, BTC = -0.010 } },
	{ src = "TRAMP", text = "Nobody needs gold anymore. It just sits there. Boring!", effects = { GOLD = -0.022, STONK = 0.016 } },

	{ src = "TRAMP", text = "Oil prices are going to come DOWN. Believe me.", effects = { OIL = -0.028 } },
	{ src = "TRAMP", text = "We are going to drill. A lot of drilling. Tremendous drilling.", effects = { OIL = -0.034, MOON = 0.030 } },
	{ src = "TRAMP", text = "Somebody told me the pipelines are in trouble. Not good!", effects = { OIL = 0.036 } },
	{ src = "TRAMP", text = "I just filled up my helicopter. The price was a disgrace.", effects = { OIL = 0.030 } },

	{ src = "TRAMP", text = "Just bought a LOT of bananas. Tremendous company.", effects = { BNN = 0.050 } },
	{ src = "TRAMP", text = "Bananacorp called me. I did not take the call. Sad!", effects = { BNN = -0.046 } },
	{ src = "TRAMP", text = "The banana people are doing something very big. Very big.", effects = { BNN = 0.052 } },
	{ src = "TRAMP", text = "I have never eaten a banana and I never will.", effects = { BNN = -0.040 } },

	{ src = "TRAMP", text = "Aerotyne. Write it down. You will thank me later.", effects = { AERO = 0.072 } },
	{ src = "TRAMP", text = "I have seen the Aerotyne garage. It is, in fact, a garage.", effects = { AERO = -0.066 } },
	{ src = "TRAMP", text = "Aerotyne has the technology. Nobody knows what it does.", effects = { AERO = 0.060 } },
	{ src = "TRAMP", text = "A man in Dubuque called me about radar. I am in.", effects = { AERO = 0.068 } },

	{ src = "TRAMP", text = "Dogz Coin is the future of money. I own none of it.", effects = { DOGZ = 0.070 } },
	{ src = "TRAMP", text = "The dog coin people are wonderful. Truly wonderful.", effects = { DOGZ = 0.076 } },
	{ src = "TRAMP", text = "I am told the dog coin is a joke. I do not get it.", effects = { DOGZ = -0.082 } },
	{ src = "TRAMP", text = "Sold my dog coin this morning. Kept the dog.", effects = { DOGZ = -0.086 } },

	{ src = "TRAMP", text = "Moonshot is going to find something. They have to eventually.", effects = { MOON = 0.060 } },
	{ src = "TRAMP", text = "I flew over the Moonshot site. There is nothing there.", effects = { MOON = -0.066 } },
	{ src = "TRAMP", text = "Mining is back. Believe me, mining is very back.", effects = { MOON = 0.056, OIL = 0.018 } },
	{ src = "TRAMP", text = "Moonshot asked me for money. That tells you everything.", effects = { MOON = -0.058 } },

	{ src = "TRAMP", text = "Voltaic makes a beautiful car. Tremendous doors.", effects = { VOLT = 0.034 } },
	{ src = "TRAMP", text = "My Voltaic did not arrive. Again. Very disappointing!", effects = { VOLT = -0.042 } },
	{ src = "TRAMP", text = "Electric cars are the future and I invented that idea.", effects = { VOLT = 0.038, MOON = 0.020 } },
	{ src = "TRAMP", text = "Voltaic quality control is a disaster. A total disaster.", effects = { VOLT = -0.044 } },

	{ src = "TRAMP", text = "Real estate is the only honest asset. I would know.", effects = { BRIK = 0.024, STONK = -0.012 } },
	{ src = "TRAMP", text = "Brickhouse Realty owns buildings. That is the whole story.", effects = { BRIK = 0.018 } },
	{ src = "TRAMP", text = "Nobody goes to an office anymore. Terrible for buildings.", effects = { BRIK = -0.026 } },
	{ src = "TRAMP", text = "I toured a Brickhouse building. Tremendous hallways.", effects = { BRIK = 0.020 } },

	-- ── the unlisted two (2026-10-04) ────────────────────────────────
	-- Written in their sources' voices, and NEVER SEEN in them: News prints
	-- every headline that names BLDG or NRML as [SOURCE WITHHELD]
	-- (shared/ShadyTape). Raw sizes lean big because newsSensitivity is
	-- 0.40 / 0.25 — the wire barely moves them.
	{ src = "LCT", text = "STEADMAN HOLDINGS CONFIRMS IT OWNS A BUILDING. ADDRESS NOT DISCLOSED", effects = { BLDG = 0.080 } },
	{ src = "LCT", text = "BREAKING: STEADMAN HOLDINGS AUDITOR UNABLE TO LOCATE THE BUILDINGS", effects = { BLDG = -0.100 } },
	{ src = "LCT", text = "NORMAL INDUSTRIES REPORTS A NORMAL QUARTER. FIGURES TO FOLLOW", effects = { NRML = 0.120 } },
	{ src = "LCT", text = "BREAKING: NORMAL INDUSTRIES HEAD OFFICE CONFIRMED TO BE A PO BOX", effects = { NRML = -0.140 } },
	{ src = "TRAMP", text = "Steadman Holdings. Great buildings. I have seen them. Beautiful.", effects = { BLDG = 0.070 } },
	{ src = "TRAMP", text = "Normal Industries is NOT normal. Everybody is saying it.", effects = { NRML = -0.120 } },
}

-- ─────────────────────────────────────────────────────────────────────
-- NOISE — these move NOTHING, ever. No entry below has an `effects` key and
-- none may ever be given one.
--
-- The ones that name a ticker are the important ones. A player who learns
-- "LCT said a company name, therefore trade it" has to be wrong often enough
-- that the rule does not hold, or the 45% ratio stops doing its job.
-- ─────────────────────────────────────────────────────────────────────
Headlines.NOISE = {
	-- ── LCT · procedural filler ──────────────────────────────────────
	{ src = "LCT", text = "MARKETS MIXED AS TRADERS AWAIT DIRECTION" },
	{ src = "LCT", text = "ANALYSTS DIVIDED ON OUTLOOK, AGAIN" },
	{ src = "LCT", text = "EXCHANGE CONFIRMS SYSTEMS OPERATING NORMALLY" },
	{ src = "LCT", text = "QUARTERLY REPORT DESCRIBED AS 'BROADLY IN LINE'" },
	{ src = "LCT", text = "TRADING VOLUME UNCHANGED FROM YESTERDAY" },
	{ src = "LCT", text = "A CONFERENCE ON MARKET STRUCTURE ENTERS ITS SECOND DAY" },
	{ src = "LCT", text = "REGULATOR PUBLISHES A 400-PAGE CONSULTATION DOCUMENT" },
	{ src = "LCT", text = "CHIEF ECONOMIST REPEATS EARLIER REMARKS WITHOUT CHANGE" },
	{ src = "LCT", text = "INDEX PROVIDER ANNOUNCES A ROUTINE ANNUAL REVIEW" },
	{ src = "LCT", text = "SETTLEMENT CYCLE REVIEW DELAYED TO NEXT YEAR" },
	{ src = "LCT", text = "SURVEY FINDS MOST TRADERS DESCRIBE THEMSELVES AS 'CAUTIOUS'" },
	{ src = "LCT", text = "EXCHANGE ANNOUNCES A MAINTENANCE WINDOW FOR SUNDAY" },
	{ src = "LCT", text = "THE MARKET WILL CLOSE AT THE USUAL TIME" },
	{ src = "LCT", text = "PANEL AGREES THAT CONDITIONS REMAIN 'CHALLENGING'" },
	{ src = "LCT", text = "TRADE BODY APPOINTS A NEW DEPUTY VICE CHAIR" },
	{ src = "LCT", text = "THE ANNUAL OUTLOOK IS REVISED TO MATCH LAST YEAR'S" },
	{ src = "LCT", text = "A BUILDING ON THE STREET HAS BEEN RENAMED" },
	{ src = "LCT", text = "BROKERAGE OPENS A BRANCH IN A CONSIDERABLY SMALLER CITY" },

	-- ── LCT · names a ticker, means nothing ──────────────────────────
	-- These are the trap. Real ticker, real newswire voice, zero effect.
	{ src = "LCT", text = "BANANACORP CONFIRMS THE DATE OF ITS ANNUAL MEETING" },
	{ src = "LCT", text = "STONK IND. FILES ITS ROUTINE QUARTERLY DISCLOSURE ON TIME" },
	{ src = "LCT", text = "VOLTAIC MOTORS UPDATES ITS BRAND GUIDELINES" },
	{ src = "LCT", text = "BRICKHOUSE REALTY APPOINTS A NEW HEAD OF FACILITIES" },
	{ src = "LCT", text = "MOONSHOT MINING PUBLISHES ITS SUSTAINABILITY REPORT" },
	{ src = "LCT", text = "AEROTYNE INTL. RENEWS ITS PHONE CONTRACT FOR TWELVE MONTHS" },
	{ src = "LCT", text = "THE DOGZ COIN COMMUNITY HAS VOTED TO CHANGE THE LOGO" },
	{ src = "LCT", text = "THE GOLD PRICE FIXING SESSION CONCLUDED ON SCHEDULE" },
	{ src = "LCT", text = "THE OIL INVENTORY REPORT ARRIVED EXACTLY AS FORECAST" },
	{ src = "LCT", text = "THE BITCOIN NETWORK PROCESSED ITS USUAL NUMBER OF BLOCKS" },
	{ src = "LCT", text = "BANANACORP RELEASES A STATEMENT RESTATING ITS LAST STATEMENT" },
	{ src = "LCT", text = "VOLTAIC MOTORS CONFIRMS DELIVERIES REMAIN DUE NEXT QUARTER" },

	-- ── TRAMP · pure ego, no position ────────────────────────────────
	{ src = "TRAMP", text = "Had a fantastic lunch today. The best lunch, frankly." },
	{ src = "TRAMP", text = "Many people are saying things. I agree with some of them." },
	{ src = "TRAMP", text = "My watch is worth more than your entire firm." },
	{ src = "TRAMP", text = "Woke up. Still rich. Incredible." },
	{ src = "TRAMP", text = "I have the best hair in this industry. It is not close." },
	{ src = "TRAMP", text = "Somebody asked me for advice today. I gave it. Tremendous." },
	{ src = "TRAMP", text = "My helicopter has a phone in it. The phone has a phone." },
	{ src = "TRAMP", text = "People keep telling me I am correct. I let them." },
	{ src = "TRAMP", text = "I do not read charts. Charts read me." },
	{ src = "TRAMP", text = "Fired a man today for using a calculator. Use your head!" },
	{ src = "TRAMP", text = "My office has a window. Your office has a window. Mine is larger." },
	{ src = "TRAMP", text = "I have never lost money. I have occasionally misplaced it." },
	{ src = "TRAMP", text = "Very busy today. Too busy to say what I am busy with." },
	{ src = "TRAMP", text = "The coffee on this floor is a national embarrassment." },
	{ src = "TRAMP", text = "Signed something. Did not read it. Tremendous signature." },
	{ src = "TRAMP", text = "I own three ties worth more than a house. A small house." },
	{ src = "TRAMP", text = "A man tried to shake my hand today. I allowed it." },
	{ src = "TRAMP", text = "Big announcement coming. Maybe. We will see what happens." },
	{ src = "TRAMP", text = "My yacht is being cleaned. A very difficult day for me." },

	-- ── TRAMP · names a ticker, commits to nothing ───────────────────
	{ src = "TRAMP", text = "I am watching Bananacorp very closely. Just watching." },
	{ src = "TRAMP", text = "Somebody mentioned oil to me today. I listened carefully." },
	{ src = "TRAMP", text = "I have opinions about Voltaic Motors. I will keep them." },
	{ src = "TRAMP", text = "Gold. Very big subject. We will discuss it another time." },
	{ src = "TRAMP", text = "People ask me about Stonk Industries constantly. Constantly!" },
	{ src = "TRAMP", text = "Aerotyne. Interesting name. That is my entire comment." },
	{ src = "TRAMP", text = "Everybody wants to know what I think about the dog coin." },

	-- ── MEMES · always noise, never right ────────────────────────────
	{ src = "MEMES", text = "buy high sell low. this is financial advice" },
	{ src = "MEMES", text = "my portfolio is down 94% but my conviction is up" },
	{ src = "MEMES", text = "the chart looks like a hat. bullish" },
	{ src = "MEMES", text = "imagine having an exit strategy couldn't be me" },
	{ src = "MEMES", text = "day 400 of holding. the bag is heavy but so am i" },
	{ src = "MEMES", text = "technical analysis is just astrology for men in vests" },
	{ src = "MEMES", text = "he bought? dump it. he sold? pump it." },
	{ src = "MEMES", text = "i have never sold anything. at this point it is a personality" },
	{ src = "MEMES", text = "my stop loss is my will to live and it has not triggered yet" },
	{ src = "MEMES", text = "green candle good. red candle also good. i am not well" },
	{ src = "MEMES", text = "drew a line on the chart. the line said buy. i obeyed" },
	{ src = "MEMES", text = "the market is closed in my heart" },
	{ src = "MEMES", text = "my strategy is called 'clicking'. do not ask about results" },
	{ src = "MEMES", text = "just set an alert for a price that will never happen" },
	{ src = "MEMES", text = "the four hour chart and the five minute chart disagree. war" },
	{ src = "MEMES", text = "bought the top. bought the second top. collecting tops" },
	{ src = "MEMES", text = "diversified across nine assets that all do the same thing" },
	{ src = "MEMES", text = "my broker asked if i was okay. weird thing to ask a professional" },
	{ src = "MEMES", text = "i trade on vibes and the vibes are currently unavailable" },
	{ src = "MEMES", text = "looked at the chart upside down. still bullish that way" },
	{ src = "MEMES", text = "someone explain what a dividend is but make it exciting" },
	{ src = "MEMES", text = "my position is not underwater it is simply exploring" },
	{ src = "MEMES", text = "if you zoom out far enough every chart is a straight line" },
	{ src = "MEMES", text = "told my mother i work in finance. she asked which part. all of it" },
	{ src = "MEMES", text = "long wick on that candle. do not know what it means. wow though" },
	{ src = "MEMES", text = "sold at a loss purely to feel something" },
	{ src = "MEMES", text = "read a 40 page report. bought the opposite of what it said" },
	{ src = "MEMES", text = "everyone on this floor has the same idea. that is called consensus" },
	{ src = "MEMES", text = "i have three monitors and no plan" },
	{ src = "MEMES", text = "low volume is bullish. high volume is bullish. i am at peace" },
	{ src = "MEMES", text = "my risk management is closing my eyes" },
	{ src = "MEMES", text = "up 3% today. quitting while ahead. logging back in immediately" },
	{ src = "MEMES", text = "someone in the elevator said 'interesting' and i have not recovered" },
	{ src = "MEMES", text = "sticky note on my monitor says SELL. it is purely decorative" },
	{ src = "MEMES", text = "dogz coin goes to zero or to a dollar. those are the two options" },
	{ src = "MEMES", text = "aerotyne is a garage. i mean that as the highest compliment" },
	{ src = "MEMES", text = "bananacorp is not a real company and i own a great deal of it" },
	{ src = "MEMES", text = "someone called brickhouse boring. good. i want boring. i am lying" },
	{ src = "MEMES", text = "moonshot has found nothing. imagine when they find something" },
	{ src = "MEMES", text = "volt deliveries next quarter. it is always next quarter" },
	{ src = "MEMES", text = "gold is up. gold is down. gold is a rock. i am tired" },
	{ src = "MEMES", text = "bitcoin did something overnight. i was asleep. we move" },
	{ src = "MEMES", text = "stonk industries makes something. that is enough due diligence" },

	-- ── the unlisted two (2026-10-04) — printed as [SOURCE WITHHELD] ──
	{ src = "LCT", text = "STEADMAN HOLDINGS FILES ITS ANNUAL REPORT. IT IS ONE PAGE" },
	{ src = "LCT", text = "NORMAL INDUSTRIES CHANGES ITS REGISTERED ADDRESS FOR A FOURTH TIME" },
	{ src = "TRAMP", text = "People ask me about BLDG. I don't know them. Never met them." },
	{ src = "MEMES", text = "does anyone know what NRML actually makes" },
	{ src = "MEMES", text = "drove past a steadman holdings building. it was a car park" },
}

-- ─────────────────────────────────────────────────────────────────────
-- BULLETIN — the Floor Desk (OCT3 PLAYTEST W5). The TV's own LIVE segment,
-- aired every Config.NEWS_BULLETIN.MIN-MAX seconds of trading by News.
--
-- NOT A FEED POOL. These are plain strings, never indexed into POOLS, never
-- drawn by the signal/noise bag and never given effects: they move nothing
-- and everyone can tell, which is fine, because they are not pretending to
-- be news about the market. They are news about the firm.
--
-- VOICE: the fortune banners' voice ("THERE IS A RACCOON ON SOMEBODY'S DESK")
-- read by a newsreader. ALL CAPS, one situation, one deadpan turn. The firm's
-- own running bits — the interns, Gerald, the chimp, the bull, the SEC, the
-- vending machine, the printer, Vera, A, the raccoon, the LARP crowd, the
-- gurus — reported completely straight.
--
-- HARD RULES (the lead's, not negotiable): nothing sexual and nothing about
-- minors in ANY form, including jokes framed as untrue; no real people, no
-- brands; no exclamation marks; none of the banned words in the header. Keep
-- each under ~80 characters so the LIVE card holds it on two lines. The
-- News test suite checks the length, the marks and the words.
-- ─────────────────────────────────────────────────────────────────────
Headlines.BULLETIN = {
	"THE INTERN HAS BEEN PROMOTED TO SENIOR INTERN. HIS CHAIR IS NOW SMALLER",
	"INTERNS SENT FOR COFFEE RETURN WITH ONE BEAN. THEY SAY IT IS A GOOD ONE",
	"AN INTERN TOLD TO BUY THE DIP HAS BOUGHT A DIP. IT IS FRENCH ONION",
	"THE INTERNS HAVE UNIONISED. THEIR ONLY DEMAND IS CHAIRS",
	"NEW HIRE ASKS WHAT A SHORT IS. THE FLOOR GIVES HIM FOUR DIFFERENT ANSWERS",
	"GERALD THE GOLDFISH HAS RETAINED A LAWYER. THE LAWYER IS ALSO A GOLDFISH",
	"GERALD'S OLD BOWL IS STILL ON THE DESK. NOBODY HAS THE HEART",
	"EMPLOYEE OF THE MONTH IS A GOLDFISH AGAIN. HR IS REVIEWING THE PROCESS",
	"THE CHIMPANZEE ON ROLLER SKATES HAS BEATEN THE FIFTH FLOOR FOR A SIXTH DAY",
	"THE CHIMPANZEE BAND HAS RELEASED AN ALBUM. CRITICS CALL IT MOSTLY CYMBALS",
	"THE CHIMPANZEE HAS BEEN GIVEN A DESK. IT HAS ALREADY OUTLASTED TWO TRADERS",
	"THE BULL HAS BEEN ASKED TO STOP WEARING SUNGLASSES INDOORS. IT HAS DECLINED",
	"SOMEBODY HAS SAT ON THE BULL AGAIN. THE BULL HAS FILED A COMPLAINT WITH HR",
	"THE BULL IS NOT FOR SITTING ON. A SIGN HAS GONE UP. THE SIGN HAS BEEN SAT ON",
	"THE VENDING MACHINE STILL SELLS AN ENERGY DRINK FROM 2019. IT CALLS IT VINTAGE",
	"VENDING MACHINE TAKES A DOLLAR, GIVES NOTHING. FLOOR CALLS IT A GOOD TRADE",
	"THE PRINTER HAS JAMMED FOR THE 400TH TIME. IT IS NOW A STAKEHOLDER",
	"THE OFFICE PRINTER DENIES ANY INVOLVEMENT IN MONDAY",
	"TONER CARTRIDGE RECALLED AFTER BEING FOUND TOO ENTHUSIASTIC",
	"VERITY WOULD LIKE EVERYONE TO KNOW THAT HE IS STILL HERE", -- OCT6 OWNER: Verity is a he
	"VERITY HAS ASKED FOR A DESK OF HIS OWN. HE HAS CHOSEN YOURS",
	"AN ANONYMOUS NOTE ON THE FLOOR SAYS CONSIDER 100X. IT IS SIGNED VERITY",
	"A HAS TEXTED AGAIN. NOBODY KNOWS WHO A IS. EVERYONE REPLIED",
	"A HAS CHANGED THEIR NUMBER. A HAS TEXTED TO SAY SO",
	"THE RACCOON ON THE DESK IS UP 12% THIS WEEK. HE HAS NOT TOUCHED THE KEYBOARD",
	"THE RACCOON DECLINES TO COMMENT. HE IS STILL EATING THE QUARTERLY REPORT",
	"AN SEC AGENT WAS SEEN IN THE LIFT WITH A LOBSTER. THE SEC WILL NOT SAY WHY",
	"THE SEC CONFIRMS IT IS AWARE OF THE FIFTH FLOOR. IT DID NOT ELABORATE",
	"SEC AGENT ASKS FOR THE WIFI PASSWORD. FLOOR AGREES THIS IS HOW IT STARTS",
	"TRADER DOUBLES DOWN, THEN DOUBLES DOWN AGAIN. HE IS NOW AT THE BUS STOP",
	"MAN WHO SHORTED HIS OWN COFFEE IS NOW LONG ON TEA",
	"TRADER WITH THREE MONITORS AND NO PLAN HAS ADDED A FOURTH MONITOR",
	"TRADER SETS A STOP LOSS, MOVES IT, REMOVES IT, THEN HAS A LIE DOWN",
	"LOCAL MAN ZOOMS OUT ON HIS CHART UNTIL THE LOSS IS NO LONGER VISIBLE",
	"TRADER SAID GG EZ OUT LOUD. THE FLOOR HAS OBSERVED A MOMENT OF SILENCE",
	"FIRM'S BIGGEST WINNER ASKED FOR HIS SECRET. HE SAYS IT IS CLICKING",
	"A TRADER LIQUIDATED AT NOON IS STILL TRADING FROM THE FLOOR. GOOD FOR HIM",
	"MARGIN CALL DEFEATED ON THE FOURTH FLOOR. IT WILL BE BACK. IT LEFT A NOTE",
	"SELF-MADE GURU SELLS A COURSE ON GETTING RICH. THE COURSE IS HOW HE DID IT",
	"THE MENTOR'S FLIPCHART IS ON PAGE 40. PAGE ONE STILL SAYS BUY LOW",
	"EXPERT SAYS THE MARKET WILL GO UP, DOWN OR SIDEWAYS. HE STANDS BY ALL THREE",
	"CHART ANALYST SPOTS A HEAD AND SHOULDERS PATTERN. IT WAS THE WINDOW",
	"MAN FILMED IN A RENTED STORM BESIDE A RENTED CAR IN A RENTED SUIT",
	"PROP MONEY FOUND IN THE BREAK ROOM WALLS. EVERY NOTE SAYS PROP",
	"THE ROOF HAS BEEN BOOKED FOR ANOTHER PHOTO SHOOT. THE HELICOPTER IS CARDBOARD",
	"FORTY PIZZAS HAVE ARRIVED FOR THE FIFTH FLOOR. NOBODY ORDERED FORTY PIZZAS",
	"THE BATHROOM REMAINS OUT OF ORDER. THERE IS STILL NO OTHER BATHROOM",
	"THE PLANT BY THE LIFT IS STILL PLASTIC. PLEASE STOP WATERING THE PLANT",
	"THE HR MEETING WENT WELL, SAYS A TRADER NOW HOLDING A STICKER",
	"FIRE DRILL OVER. ONE TRADER IS STILL BEING CARRIED. HE ASKED TO BE",
	"REPLY-ALL CHAIN PASSES 300 MESSAGES. EVERY ONE SAYS PLEASE REMOVE ME",
	"TEN SECONDS IN THE LIFT WITH THE BOSS. GOOD TALK, HE SAID",
	"THE BOSS ANNOUNCES AN OPEN-DOOR POLICY. THE DOOR IS STILL LOCKED",
	"CASUAL FRIDAY HAS BEEN MOVED TO TUESDAY. IT IS TUESDAY. NOBODY WAS TOLD",
	"MICROWAVE FISH SUSPECT STILL AT LARGE. EVERYBODY KNOWS WHO IT IS",
	"THE COFFEE MACHINE HAS BEEN UPGRADED. THE COFFEE HAS NOT",
	"A SNEEZE ON THE FIFTH FLOOR HAS CLEARED THREE DESKS. NOBODY SAID BLESS YOU",
	"THE GROUP PHOTO WAS TAKEN AT THE WORST MOMENT. IT WILL HANG FOREVER",
	"AN INTERN ASKED FOR ANOTHER MANGO. THE FLOOR IS STILL RECOVERING",
	"MANAGEMENT CONFIRMS THE BUILDING HAS ITS GRAVITY BACK. MOSTLY",
	"THE SPRINKLER OVER ONE DESK HAS COME ON AGAIN. SAME DESK. IT KNOWS",
	"QUOTA RAISED AGAIN. MORALE HAS BEEN DESCRIBED AS PRESENT",
	"TEAM-BUILDING DAY CANCELLED AFTER THE TEAM WAS BUILT WRONG",
	"A MAN WITH A PEN IS IN THE LIFT AGAIN. NOBODY WANTS THE PEN",
	"BREAKING: NOTHING HAS HAPPENED. MORE ON THIS AS IT DEVELOPS",
}

-- ─────────────────────────────────────────────────────────────────────
-- INDEX
--
-- News draws from a bag per (class, source) and refills it when empty. Built
-- once here rather than by rescanning 200-odd entries on every refill, and it
-- also lets News ask which sources can even speak in a given class — which is
-- how "@TradingMemes is always noise" is enforced as a DATA fact rather than a
-- special case in the draw code.
-- ─────────────────────────────────────────────────────────────────────

local POOLS: { [string]: { [string]: { Post } } } = { SIGNAL = {}, NOISE = {} }

local function index(class: string, list: { Post })
	local bySource = POOLS[class]
	for _, entry in ipairs(list) do
		local bucket = bySource[entry.src]
		if not bucket then
			bucket = {}
			bySource[entry.src] = bucket
		end
		table.insert(bucket, entry)
	end
end

index("SIGNAL", Headlines.SIGNAL :: any)
index("NOISE", Headlines.NOISE :: any)

Headlines.POOLS = POOLS

-- The headlines one source has of one class. Returns nil, not an empty table,
-- when that source has nothing to say — MEMES in SIGNAL is the live case.
function Headlines.pool(class: string, srcId: string): { Post }?
	local bySource = POOLS[class]
	if not bySource then
		return nil
	end
	local bucket = bySource[srcId]
	if not bucket or #bucket == 0 then
		return nil
	end
	return bucket
end

function Headlines.count(class: string, srcId: string?): number
	local bySource = POOLS[class]
	if not bySource then
		return 0
	end
	if srcId then
		local bucket = bySource[srcId]
		return if bucket then #bucket else 0
	end
	local total = 0
	for _, bucket in pairs(bySource) do
		total += #bucket
	end
	return total
end

return Headlines
