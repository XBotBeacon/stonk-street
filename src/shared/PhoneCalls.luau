--!strict
--[[
	PhoneCalls — the words spoken down the desk phone. DATA ONLY.

	HOW A CALL WORKS

	During a trading day a trader's desk phone rings. While it rings the card
	shows a random line from GREETINGS. When the player answers, the card shows
	the caller's name, 1-3 short lines of dialogue and 2-3 response buttons. If
	the player ignores it (or picks an IGNORE option) the caller signs off with a
	random line from HANGUPS.

	THE ONE RULE: THE DIALOGUE NEVER GIVES AWAY THE OUTCOME

	Whether a call turns out GOOD or BAD for the firm is rolled by the server's
	luck system AFTER the player chooses. Nothing in this file decides that, and
	nothing in this file may hint at it. Every caller is some flavour of shady
	guy; a genuine insider and a con man must sound equally sketchy and equally
	confident. Never write a line that says "this is a scam" or "this is legit"
	with certainty, and never give a caller name that implies honesty. The pool
	is big (~200 calls) so memorising it buys the player nothing.

	FIELDS

	id       kind prefix + 3-digit number, unique (tip_001, pitch_014, ...).
	kind     "TIP" | "PITCH" | "FAVOR" | "WARNING" | "WILDCARD".
	caller   nil (omitted) = server picks a random name from CALLERS. Set only
	         when the dialogue needs a specific persona.
	lines    1-3 strings, each <= 90 characters.
	options  2-3 { label, act }. label: ALL CAPS, <= 16 chars. act by kind:
	           TIP       FOLLOW (trade with the tip) | FADE (trade against) | IGNORE
	           PITCH     INVEST | DECLINE
	           FAVOR     PAY | REFUSE
	           WARNING   ACT (hide money / lie low / hedge) | IGNORE
	           WILDCARD  ACCEPT | DECLINE | IGNORE

	PLACEHOLDERS (filled by the server before display)

	{ASSET}       ticker, e.g. VOLT
	{ASSET_NAME}  full name, e.g. Voltaic Motors
	{DIR}         "UP" or "DOWN"
	{AMOUNT}      a dollar figure
	{PLAYER}      the answering player's display name

	TIP calls always speak through {ASSET}/{DIR} so the server's chosen asset
	and direction match what the caller said. PITCH/WILDCARD calls may name a
	ticker's company for flavour because they do not resolve against a price.

	TONE: 80s-90s finance hustle, cocky, funny, a bit sleazy, PG-13. No drugs,
	no sex, no slurs, no real people or companies, no tragedies.
]]

export type CallOption = {
	label: string,
	act: string,
}

export type Call = {
	id: string,
	kind: string,
	caller: string?,
	lines: { string },
	options: { CallOption },
}

local PhoneCalls = {}

PhoneCalls.CALLERS = {
	"SHADY GUY",
	"UNKNOWN NUMBER",
	"BLOCKED NUMBER",
	"PRIVATE NUMBER",
	"YOUR COUSIN VINNIE",
	"A MAN CALLED DONNIE",
	"GUY FROM THE YACHT",
	"SWISS BANKER",
	"TIPSTER (PAYPHONE)",
	"GUY IN A TRACKSUIT",
	"MYSTERY LADY",
	"OLD MAN FROM THE FLOOR",
	"SOMEBODY'S NEPHEW",
	"THE SHOESHINE GUY",
	"EX-EMPLOYEE (ANGRY)",
	"RIVAL FIRM PARTNER",
	"BOILER ROOM MANAGER",
	"A GUY NAMED SAL",
	"MR. NOBODY",
	"YOUR OLD ROOMMATE",
	"CAR PHONE GUY",
	"GUY FROM THE STEAKHOUSE",
	"THE ACCOUNTANT",
	"GOLF BUDDY",
	"FRIEND OF A FRIEND",
	'"TONY"',
	"THE BAGEL GUY",
	"A VOICE",
	"LIMO DRIVER",
	"DOORMAN AT THE CLUB",
	"THE CONSULTANT",
	"BIG MIKE",
	"UNCLE FRANK",
	"BROKER FROM JERSEY",
	"GUY WITH A PAGER",
	"YOUR DENTIST",
}

PhoneCalls.GREETINGS = {
	"Who gave this guy your number?",
	"It's ringing. It's always ringing.",
	"Unknown number. Of course.",
	"This could be a fortune. Or a lawsuit.",
	"Nobody good calls during market hours.",
	"Somebody wants to make you rich. Supposedly.",
	"The phone smells like trouble.",
	"Pick up. Or don't. It'll call back.",
	"Another genius with an idea.",
	"Line 2. The shady line.",
	'Caller ID just says "DON\'T".',
	"Could be the Swiss. Could be your cousin.",
	"RING RING. Money's calling. Maybe.",
	"Somebody's breathing heavily on line 1.",
	"The desk phone is vibrating off the desk.",
	"Answer it, big shot.",
	"A payphone is calling you. Again.",
	"Every call's a coin flip. Flip it.",
}

PhoneCalls.HANGUPS = {
	"*click*",
	"Your loss, pal. *click*",
	"Fine. I'll call your rival.",
	"Nobody ignores me twice. *click*",
	"You'll regret this. Or not. *click*",
	"Okay, I'll call back. I always call back.",
	"Hello? Hello?! Unbelievable. *click*",
	"Guess I'll take this to the Swiss.",
	"My tip. My money. My yacht. Bye.",
	"Don't come crying to me at the closing bell.",
	"Remember this moment, {PLAYER}. *click*",
	"*dial tone*",
	"I didn't want to tell you anyway.",
	"Voicemail? Who uses voicemail? *click*",
	"Fine, I'll tell Vinnie instead.",
	"Lost you in a tunnel. Wait, I'm in the tunnel.",
	"You're gonna see this on the ticker and weep.",
}

PhoneCalls.CALLS = {
	------------------------------------------------------------------ TIP (70)
	{
		id = "tip_001",
		kind = "TIP",
		lines = { "Listen. {ASSET}. {DIR}. By lunch.", "You didn't hear it from me. You didn't hear it at all." },
		options = {
			{ label = "RIDE IT", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_002",
		kind = "TIP",
		lines = {
			"My brother-in-law cleans the boardroom at {ASSET_NAME}.",
			"He says the whiteboard says {DIR}. In red marker.",
		},
		options = {
			{ label = "SEND IT", act = "FOLLOW" },
			{ label = "INVERSE HIM", act = "FADE" },
			{ label = "CLICK", act = "IGNORE" },
		},
	},
	{
		id = "tip_003",
		kind = "TIP",
		lines = { "{ASSET} is going {DIR}. Don't ask how I know. I know." },
		options = {
			{ label = "I'M IN", act = "FOLLOW" },
			{ label = "DO THE OPPOSITE", act = "FADE" },
			{ label = "NOT TODAY", act = "IGNORE" },
		},
	},
	{
		id = "tip_004",
		kind = "TIP",
		caller = "GUY FROM THE YACHT",
		lines = {
			"Can you hear me? The wind's crazy out here.",
			"{ASSET}. {DIR}. Big. Tell nobody. Tell everybody. No. Nobody.",
		},
		options = {
			{ label = "TRUST HIM", act = "FOLLOW" },
			{ label = "BET AGAINST", act = "FADE" },
			{ label = "WRONG NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_005",
		kind = "TIP",
		lines = {
			"Hey {PLAYER}. It's me. You know. Me.",
			"{ASSET} goes {DIR} before the closing bell. Bet the farm. Or a barn.",
		},
		options = {
			{ label = "LOAD UP", act = "FOLLOW" },
			{ label = "TAKE THE OTHER", act = "FADE" },
			{ label = "PASS", act = "IGNORE" },
		},
	},
	{
		id = "tip_006",
		kind = "TIP",
		lines = {
			"I got a guy who's got a guy who golfs with the guy.",
			"The guy says {ASSET} {DIR}. The guy has never missed a putt.",
		},
		options = {
			{ label = "FOLLOW", act = "FOLLOW" },
			{ label = "FADE", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_007",
		kind = "TIP",
		lines = {
			"TRAMP is posting about {ASSET} in ten minutes. I saw the draft.",
			"It's all caps. Direction: {DIR}.",
		},
		options = {
			{ label = "MAKE THE TRADE", act = "FOLLOW" },
			{ label = "FLIP IT", act = "FADE" },
			{ label = "LOSE MY NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_008",
		kind = "TIP",
		caller = "SWISS BANKER",
		lines = {
			"Our clients are quietly moving on {ASSET}.",
			"Direction {DIR}. We are Swiss. We do not say this twice.",
		},
		options = {
			{ label = "FOLLOW THE SWISS", act = "FOLLOW" },
			{ label = "FADE THE SWISS", act = "FADE" },
			{ label = "DANKE, NO", act = "IGNORE" },
		},
	},
	{
		id = "tip_009",
		kind = "TIP",
		lines = { "Buddy. {ASSET_NAME}. {DIR}. I'd put my mother's house on it.", "Not MY house. Hers." },
		options = {
			{ label = "BACK THE TRUCK", act = "FOLLOW" },
			{ label = "FADE THE GUY", act = "FADE" },
			{ label = "NICE TRY", act = "IGNORE" },
		},
	},
	{
		id = "tip_010",
		kind = "TIP",
		lines = { "I'm at a payphone so this is untraceable. {ASSET}, {DIR}.", "Also I'm out of quarters so-" },
		options = {
			{ label = "RIDE IT", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_011",
		kind = "TIP",
		lines = {
			"Numbers came in early on {ASSET_NAME}. I saw 'em upside down.",
			"Pretty sure upside down still means {DIR}.",
		},
		options = {
			{ label = "SEND IT", act = "FOLLOW" },
			{ label = "INVERSE HIM", act = "FADE" },
			{ label = "CLICK", act = "IGNORE" },
		},
	},
	{
		id = "tip_012",
		kind = "TIP",
		lines = { "{ASSET}. {DIR}. That's the whole call. Bye." },
		options = { { label = "WAIT, OKAY", act = "FOLLOW" }, { label = "OTHER WAY", act = "FADE" } },
	},
	{
		id = "tip_013",
		kind = "TIP",
		caller = "YOUR COUSIN VINNIE",
		lines = {
			"Vinnie here. Remember Vinnie? Vinnie remembers you.",
			"Vinnie says {ASSET} {DIR}. Vinnie's been right twice.",
		},
		options = {
			{ label = "FOR VINNIE", act = "FOLLOW" },
			{ label = "FADE VINNIE", act = "FADE" },
			{ label = "BYE VINNIE", act = "IGNORE" },
		},
	},
	{
		id = "tip_014",
		kind = "TIP",
		lines = {
			"My horoscope, my barber AND my dentist all say {ASSET} {DIR}.",
			"That's three independent sources, pal.",
		},
		options = {
			{ label = "I'M IN", act = "FOLLOW" },
			{ label = "DO THE OPPOSITE", act = "FADE" },
			{ label = "NOT TODAY", act = "IGNORE" },
		},
	},
	{
		id = "tip_015",
		kind = "TIP",
		lines = {
			"Word on the floor at the other firm: they're all over {ASSET}.",
			"They think {DIR}. Move before they do.",
		},
		options = {
			{ label = "BEAT 'EM TO IT", act = "FOLLOW" },
			{ label = "FADE 'EM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_016",
		kind = "TIP",
		lines = {
			"There's a truck outside {ASSET_NAME} HQ. Unmarked.",
			"Unmarked trucks mean {DIR}. Everybody knows that.",
		},
		options = {
			{ label = "TRUST HIM", act = "FOLLOW" },
			{ label = "BET AGAINST", act = "FADE" },
			{ label = "WRONG NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_017",
		kind = "TIP",
		lines = { "Can't talk long. They're watching the lines.", "{ASSET}. {DIR}. Forget this number." },
		options = {
			{ label = "LOAD UP", act = "FOLLOW" },
			{ label = "TAKE THE OTHER", act = "FADE" },
			{ label = "FORGOTTEN", act = "IGNORE" },
		},
	},
	{
		id = "tip_018",
		kind = "TIP",
		lines = { "The CEO of {ASSET_NAME} just cancelled his yacht party.", "You know what that means. {DIR}. Hard." },
		options = {
			{ label = "FOLLOW", act = "FOLLOW" },
			{ label = "FADE", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_019",
		kind = "TIP",
		caller = "A MAN CALLED DONNIE",
		lines = { "It's Donnie. {ASSET}. {DIR}.", "Why are you breathing like that? Just trade, pal." },
		options = {
			{ label = "OKAY DONNIE", act = "FOLLOW" },
			{ label = "NOT DONNIE", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_020",
		kind = "TIP",
		lines = { "Quick one. {ASSET} {DIR}. Get in and you're golden.", "Or you're not. But you are." },
		options = {
			{ label = "MAKE THE TRADE", act = "FOLLOW" },
			{ label = "FLIP IT", act = "FADE" },
			{ label = "LOSE MY NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_021",
		kind = "TIP",
		lines = {
			"The Swiss are moving on {ASSET} in bulk. I heard {DIR}.",
			"Look, the connection's bad, okay? It was {DIR}.",
		},
		options = {
			{ label = "BACK THE TRUCK", act = "FOLLOW" },
			{ label = "FADE THE GUY", act = "FADE" },
			{ label = "NICE TRY", act = "IGNORE" },
		},
	},
	{
		id = "tip_022",
		kind = "TIP",
		lines = { "My kid's lemonade stand is outperforming your desk.", "Wanna fix that? {ASSET}, {DIR}. Now." },
		options = {
			{ label = "FINE. BUY IT", act = "FOLLOW" },
			{ label = "INVERSE HIM", act = "FADE" },
			{ label = "RUDE. CLICK", act = "IGNORE" },
		},
	},
	{
		id = "tip_023",
		kind = "TIP",
		lines = { "{PLAYER}! Love you, baby. {ASSET}. {DIR}. Kisses to the floor." },
		options = {
			{ label = "LOVE YOU TOO", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "WHO IS THIS", act = "IGNORE" },
		},
	},
	{
		id = "tip_024",
		kind = "TIP",
		lines = {
			"Remember the last tip I gave you? Forget it. This one's better.",
			"{ASSET}. {DIR}. Trust the process.",
		},
		options = {
			{ label = "TRUST HIM", act = "FOLLOW" },
			{ label = "BET AGAINST", act = "FADE" },
			{ label = "NO PROCESS", act = "IGNORE" },
		},
	},
	{
		id = "tip_025",
		kind = "TIP",
		caller = "GUY FROM THE STEAKHOUSE",
		lines = { "Guy at table six was crying into his steak about {ASSET}.", "Crying guys know things. {DIR}." },
		options = {
			{ label = "RIDE IT", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_026",
		kind = "TIP",
		lines = {
			"I'm telling you this as a friend and as a guy with a position.",
			"{ASSET} {DIR}. Both of those things are true.",
		},
		options = {
			{ label = "SEND IT", act = "FOLLOW" },
			{ label = "INVERSE HIM", act = "FADE" },
			{ label = "CLICK", act = "IGNORE" },
		},
	},
	{
		id = "tip_027",
		kind = "TIP",
		lines = {
			"Satellite photos of the {ASSET_NAME} parking lot. Packed.",
			"Packed means {DIR}. Or a fire drill. Probably {DIR}.",
		},
		options = {
			{ label = "I'M IN", act = "FOLLOW" },
			{ label = "DO THE OPPOSITE", act = "FADE" },
			{ label = "NOT TODAY", act = "IGNORE" },
		},
	},
	{
		id = "tip_028",
		kind = "TIP",
		caller = "TIPSTER (PAYPHONE)",
		lines = { "Beep. This is a recorded tip.", "{ASSET}, {DIR}. End of recorded tip. Beep." },
		options = {
			{ label = "FOLLOW", act = "FOLLOW" },
			{ label = "FADE", act = "FADE" },
			{ label = "BEEP BACK", act = "IGNORE" },
		},
	},
	{
		id = "tip_029",
		kind = "TIP",
		lines = { "Every chart I own points {DIR} on {ASSET}.", "I own one chart. I drew it. It's gorgeous." },
		options = {
			{ label = "LOAD UP", act = "FOLLOW" },
			{ label = "TAKE THE OTHER", act = "FADE" },
			{ label = "PASS", act = "IGNORE" },
		},
	},
	{
		id = "tip_030",
		kind = "TIP",
		lines = {
			"I don't do tips. This isn't a tip. It's a feeling about {ASSET}.",
			"The feeling is {DIR}. It's a strong feeling.",
		},
		options = {
			{ label = "FEEL IT TOO", act = "FOLLOW" },
			{ label = "FEEL OPPOSITE", act = "FADE" },
			{ label = "FEEL NOTHING", act = "IGNORE" },
		},
	},
	{
		id = "tip_031",
		kind = "TIP",
		lines = {
			"The meme crowd is screaming about {ASSET} in the chat rooms.",
			"When they scream, it goes {DIR}. Science.",
		},
		options = {
			{ label = "MAKE THE TRADE", act = "FOLLOW" },
			{ label = "FLIP IT", act = "FADE" },
			{ label = "LOSE MY NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_032",
		kind = "TIP",
		lines = { "The janitor at the exchange owes me money.", "He paid me in information. {ASSET}, {DIR}." },
		options = {
			{ label = "BACK THE TRUCK", act = "FOLLOW" },
			{ label = "FADE THE GUY", act = "FADE" },
			{ label = "NICE TRY", act = "IGNORE" },
		},
	},
	{
		id = "tip_033",
		kind = "TIP",
		lines = { "Put down the sandwich, {PLAYER}. {ASSET} is moving {DIR}.", "Pick the sandwich back up after." },
		options = {
			{ label = "RIDE IT", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "KEEP EATING", act = "IGNORE" },
		},
	},
	{
		id = "tip_034",
		kind = "TIP",
		caller = "GUY IN A TRACKSUIT",
		lines = { "Yo. {ASSET}. {DIR}. I'm in a tracksuit. I got nothing to hide." },
		options = {
			{ label = "SEND IT", act = "FOLLOW" },
			{ label = "INVERSE HIM", act = "FADE" },
			{ label = "CLICK", act = "IGNORE" },
		},
	},
	{
		id = "tip_035",
		kind = "TIP",
		lines = {
			"Insiders are trading {ASSET} with both hands.",
			"Both hands, {PLAYER}. That's a {DIR} amount of hands.",
		},
		options = {
			{ label = "I'M IN", act = "FOLLOW" },
			{ label = "DO THE OPPOSITE", act = "FADE" },
			{ label = "NOT TODAY", act = "IGNORE" },
		},
	},
	{
		id = "tip_036",
		kind = "TIP",
		lines = {
			"They're announcing something at {ASSET_NAME} tomorrow.",
			"Big announcement. Direction {DIR}. Podium's already rented.",
		},
		options = {
			{ label = "TRUST HIM", act = "FOLLOW" },
			{ label = "BET AGAINST", act = "FADE" },
			{ label = "WRONG NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_037",
		kind = "TIP",
		lines = {
			"I ran the numbers on {ASSET} on a napkin.",
			"Napkin says {DIR}. Napkins don't lie. They just stain.",
		},
		options = {
			{ label = "FOLLOW NAPKIN", act = "FOLLOW" },
			{ label = "FADE NAPKIN", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_038",
		kind = "TIP",
		caller = "OLD MAN FROM THE FLOOR",
		lines = {
			"Forty years on the floor, kid. I smell {ASSET} going {DIR}.",
			"Also I smell your cologne. Too much.",
		},
		options = {
			{ label = "YES SIR", act = "FOLLOW" },
			{ label = "OKAY BOOMER", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_039",
		kind = "TIP",
		lines = { "The rival desk just made a huge move on {ASSET}. I heard yelling.", "The yelling sounded {DIR}." },
		options = {
			{ label = "LOAD UP", act = "FOLLOW" },
			{ label = "TAKE THE OTHER", act = "FADE" },
			{ label = "PASS", act = "IGNORE" },
		},
	},
	{
		id = "tip_040",
		kind = "TIP",
		lines = { "My psychic's been wrong nine times in a row. She's due.", "She says {ASSET} {DIR}." },
		options = {
			{ label = "SHE'S DUE", act = "FOLLOW" },
			{ label = "MAKE IT TEN", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_041",
		kind = "TIP",
		lines = { "It's your lucky day, {PLAYER}. {ASSET}. {DIR}.", "I call everybody on their lucky day. Busy guy." },
		options = {
			{ label = "MAKE THE TRADE", act = "FOLLOW" },
			{ label = "FLIP IT", act = "FADE" },
			{ label = "LOSE MY NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_042",
		kind = "TIP",
		lines = { "Weather's turning. {ASSET} goes {DIR}.", "I'm a weatherman. Kind of. I own a window." },
		options = {
			{ label = "BACK THE TRUCK", act = "FOLLOW" },
			{ label = "FADE THE GUY", act = "FADE" },
			{ label = "NICE TRY", act = "IGNORE" },
		},
	},
	{
		id = "tip_043",
		kind = "TIP",
		lines = {
			"I know a caddie at TRAMP's golf club. TRAMP's cranky today.",
			"Cranky TRAMP means {ASSET} {DIR}. Don't ask me why.",
		},
		options = {
			{ label = "RIDE IT", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_044",
		kind = "TIP",
		lines = { "Short version: {ASSET}, {DIR}.", "Long version: {ASSET}, {DIR}, trust me." },
		options = {
			{ label = "SEND IT", act = "FOLLOW" },
			{ label = "INVERSE HIM", act = "FADE" },
			{ label = "CLICK", act = "IGNORE" },
		},
	},
	{
		id = "tip_045",
		kind = "TIP",
		caller = "SOMEBODY'S NEPHEW",
		lines = {
			"My uncle told me to tell you {ASSET} {DIR}.",
			"He said you'd know what that means. Do you? I don't.",
		},
		options = {
			{ label = "THANKS KID", act = "FOLLOW" },
			{ label = "FADE UNCLE", act = "FADE" },
			{ label = "GO HOME KID", act = "IGNORE" },
		},
	},
	{
		id = "tip_046",
		kind = "TIP",
		lines = {
			"The whole board of {ASSET_NAME} just bought matching boats.",
			"Matching boats. Think about it. {DIR}.",
		},
		options = {
			{ label = "I'M IN", act = "FOLLOW" },
			{ label = "DO THE OPPOSITE", act = "FADE" },
			{ label = "NOT TODAY", act = "IGNORE" },
		},
	},
	{
		id = "tip_047",
		kind = "TIP",
		lines = { "I'm whispering because it's that good. {ASSET}. {DIR}.", "WHY CAN'T YOU HEAR ME. {ASSET}. {DIR}." },
		options = {
			{ label = "HEARD YOU", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_048",
		kind = "TIP",
		lines = { "A bank's model says {ASSET} {DIR}. The intern built the model.", "The intern is very confident." },
		options = {
			{ label = "TRUST INTERN", act = "FOLLOW" },
			{ label = "FADE INTERN", act = "FADE" },
			{ label = "PASS", act = "IGNORE" },
		},
	},
	{
		id = "tip_049",
		kind = "TIP",
		lines = {
			"Big fund just called an emergency meeting about {ASSET}.",
			"Doors locked. I heard {DIR} through the vent.",
		},
		options = {
			{ label = "TRUST HIM", act = "FOLLOW" },
			{ label = "BET AGAINST", act = "FADE" },
			{ label = "WRONG NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_050",
		kind = "TIP",
		lines = { "Listen, I got burned last week. This week I'm on fire.", "{ASSET}. {DIR}. It's my comeback story." },
		options = {
			{ label = "LOAD UP", act = "FOLLOW" },
			{ label = "TAKE THE OTHER", act = "FADE" },
			{ label = "PASS", act = "IGNORE" },
		},
	},
	{
		id = "tip_051",
		kind = "TIP",
		lines = { "The {ASSET} chart's making a shape. A real {DIR} shape.", "You see it? You gotta squint." },
		options = {
			{ label = "I SEE IT", act = "FOLLOW" },
			{ label = "SEE OPPOSITE", act = "FADE" },
			{ label = "STOP SQUINTING", act = "IGNORE" },
		},
	},
	{
		id = "tip_052",
		kind = "TIP",
		caller = "MYSTERY LADY",
		lines = { "Darling, don't ask my name. Ask about {ASSET}.", "It's going {DIR}. Ciao." },
		options = {
			{ label = "MAKE THE TRADE", act = "FOLLOW" },
			{ label = "FLIP IT", act = "FADE" },
			{ label = "CIAO", act = "IGNORE" },
		},
	},
	{
		id = "tip_053",
		kind = "TIP",
		lines = {
			"I've watched {ASSET} for three days straight. It's going {DIR}.",
			"Also my coffee is watching me back.",
		},
		options = {
			{ label = "BACK THE TRUCK", act = "FOLLOW" },
			{ label = "FADE THE GUY", act = "FADE" },
			{ label = "GO TO BED", act = "IGNORE" },
		},
	},
	{
		id = "tip_054",
		kind = "TIP",
		lines = {
			"They're printing new {ASSET} brochures. Glossy ones.",
			"Glossy means {DIR}. Everybody knows glossy.",
		},
		options = {
			{ label = "RIDE IT", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_055",
		kind = "TIP",
		lines = {
			"The {ASSET_NAME} CEO's assistant quit today. Smiling.",
			"Smiling quitters mean {DIR}. Old floor rule.",
		},
		options = {
			{ label = "SEND IT", act = "FOLLOW" },
			{ label = "INVERSE HIM", act = "FADE" },
			{ label = "CLICK", act = "IGNORE" },
		},
	},
	{
		id = "tip_056",
		kind = "TIP",
		lines = { "I'm not saying I have inside info on {ASSET}.", "I'm saying I'm inside, and I have info. {DIR}." },
		options = {
			{ label = "I'M IN", act = "FOLLOW" },
			{ label = "DO THE OPPOSITE", act = "FADE" },
			{ label = "NOT TODAY", act = "IGNORE" },
		},
	},
	{
		id = "tip_057",
		kind = "TIP",
		lines = {
			"Big money's been all over {ASSET} since six AM.",
			"Direction: {DIR}. I'm pretty sure. Ninety percent. Eighty.",
		},
		options = {
			{ label = "FOLLOW", act = "FOLLOW" },
			{ label = "FADE", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_058",
		kind = "TIP",
		lines = { "Hey champ! {ASSET}, {DIR}! Tell the boys!", "...Wait. Is this Gary? This isn't Gary." },
		options = {
			{ label = "I'M GARY NOW", act = "FOLLOW" },
			{ label = "FADE NOT-GARY", act = "FADE" },
			{ label = "NOT GARY", act = "IGNORE" },
		},
	},
	{
		id = "tip_059",
		kind = "TIP",
		caller = "THE SHOESHINE GUY",
		lines = {
			"Shined a banker's shoes this morning. He talks a lot.",
			"{ASSET}. {DIR}. That's a big tip, by the way. Hint hint.",
		},
		options = {
			{ label = "TRUST HIM", act = "FOLLOW" },
			{ label = "BET AGAINST", act = "FADE" },
			{ label = "WRONG NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_060",
		kind = "TIP",
		lines = { "Rate decision in an hour. {ASSET} reacts {DIR}. Always does." },
		options = {
			{ label = "LOAD UP", act = "FOLLOW" },
			{ label = "TAKE THE OTHER", act = "FADE" },
			{ label = "PASS", act = "IGNORE" },
		},
	},
	{
		id = "tip_061",
		kind = "TIP",
		lines = { "Mom says hi. Also {ASSET} is going {DIR}.", "Mom knows. Mom always knows." },
		options = {
			{ label = "LISTEN TO MOM", act = "FOLLOW" },
			{ label = "FADE MOM", act = "FADE" },
			{ label = "CALL MOM LATER", act = "IGNORE" },
		},
	},
	{
		id = "tip_062",
		kind = "TIP",
		caller = "UNKNOWN NUMBER",
		lines = { "*static* ...{ASSET}... *static* ...{DIR}...", "*static* ...also your car's lights are on." },
		options = {
			{ label = "MAKE THE TRADE", act = "FOLLOW" },
			{ label = "FLIP IT", act = "FADE" },
			{ label = "CHECK THE CAR", act = "IGNORE" },
		},
	},
	{
		id = "tip_063",
		kind = "TIP",
		lines = {
			"My algorithm flagged {ASSET}. It's a spreadsheet.",
			"The spreadsheet flagged {DIR}. It turned the cell green.",
		},
		options = {
			{ label = "BACK THE TRUCK", act = "FOLLOW" },
			{ label = "FADE THE GUY", act = "FADE" },
			{ label = "NICE TRY", act = "IGNORE" },
		},
	},
	{
		id = "tip_064",
		kind = "TIP",
		lines = {
			"Last three times this happened, {ASSET} went {DIR}.",
			"What happened? Doesn't matter. A pattern's a pattern.",
		},
		options = {
			{ label = "RIDE IT", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_065",
		kind = "TIP",
		caller = "BROKER FROM JERSEY",
		lines = { "Word from the pit: {ASSET} {DIR}. Heavy volume. Sweaty guys.", "Sweat doesn't lie, pal." },
		options = {
			{ label = "SEND IT", act = "FOLLOW" },
			{ label = "INVERSE HIM", act = "FADE" },
			{ label = "CLICK", act = "IGNORE" },
		},
	},
	{
		id = "tip_066",
		kind = "TIP",
		lines = { "It's a lock. {ASSET}. {DIR}. I'd bet my yacht on it.", "It's a rental. But still." },
		options = {
			{ label = "I'M IN", act = "FOLLOW" },
			{ label = "DO THE OPPOSITE", act = "FADE" },
			{ label = "NOT TODAY", act = "IGNORE" },
		},
	},
	{
		id = "tip_067",
		kind = "TIP",
		lines = { "Look out your window. See that? No? Me neither.", "Point is, {ASSET} goes {DIR}." },
		options = {
			{ label = "FOLLOW", act = "FOLLOW" },
			{ label = "FADE", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_068",
		kind = "TIP",
		caller = "EX-EMPLOYEE (ANGRY)",
		lines = { "They fired me from {ASSET_NAME} this morning.", "So here's a going-away gift: {DIR}. Enjoy." },
		options = {
			{ label = "TAKE THE GIFT", act = "FOLLOW" },
			{ label = "FADE HIM", act = "FADE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "tip_069",
		kind = "TIP",
		lines = {
			"Rumour at the club: {ASSET} {DIR} before the bell.",
			"Rumours are just news that hasn't got dressed yet.",
		},
		options = {
			{ label = "TRUST HIM", act = "FOLLOW" },
			{ label = "BET AGAINST", act = "FADE" },
			{ label = "WRONG NUMBER", act = "IGNORE" },
		},
	},
	{
		id = "tip_070",
		kind = "TIP",
		lines = { "Final answer on {ASSET}: {DIR}. Lock it in, champ." },
		options = {
			{ label = "LOCK IT IN", act = "FOLLOW" },
			{ label = "OTHER ANSWER", act = "FADE" },
			{ label = "NO ANSWER", act = "IGNORE" },
		},
	},

	---------------------------------------------------------------- PITCH (40)
	{
		id = "pitch_001",
		kind = "PITCH",
		lines = {
			"Aerotyne. Penny stock. Radar tech. Big contracts pending.",
			"Put {AMOUNT} in and you own a piece of the future.",
		},
		options = { { label = "I'M IN", act = "INVEST" }, { label = "PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_002",
		kind = "PITCH",
		caller = "GUY FROM THE YACHT",
		lines = {
			"I'm buying a second yacht. For the first yacht.",
			"Need {AMOUNT} from a partner. Returns paid in boat.",
		},
		options = { { label = "ALL ABOARD", act = "INVEST" }, { label = "SEASICK", act = "DECLINE" } },
	},
	{
		id = "pitch_003",
		kind = "PITCH",
		lines = {
			"Moonshot Mining just dug up something shiny.",
			"Could be gold. Could be a bottle cap. {AMOUNT} gets you in early.",
		},
		options = { { label = "WIRE IT", act = "INVEST" }, { label = "NO THANKS", act = "DECLINE" } },
	},
	{
		id = "pitch_004",
		kind = "PITCH",
		lines = {
			"I'm opening a steakhouse. Every table gets a stock ticker.",
			"{AMOUNT} buys you a booth and a percentage.",
		},
		options = { { label = "SIGN ME UP", act = "INVEST" }, { label = "HARD PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_005",
		kind = "PITCH",
		lines = {
			"Brickhouse Realty's got a building nobody knows about yet.",
			"Not even Brickhouse. Get in for {AMOUNT}.",
		},
		options = { { label = "TAKE MY MONEY", act = "INVEST" }, { label = "KEEP IT", act = "DECLINE" } },
	},
	{
		id = "pitch_006",
		kind = "PITCH",
		lines = { "New coin. Dogz Coin's cousin. Catz Coin.", "Presale is {AMOUNT}. The logo alone is worth it." },
		options = { { label = "MEOW. I'M IN", act = "INVEST" }, { label = "DOG PERSON", act = "DECLINE" } },
	},
	{
		id = "pitch_007",
		kind = "PITCH",
		caller = "SWISS BANKER",
		lines = {
			"We have a... private fund. Very quiet. Very Swiss.",
			"The minimum is {AMOUNT}. We do not do brochures.",
		},
		options = { { label = "WIRE IT", act = "INVEST" }, { label = "NO THANKS", act = "DECLINE" } },
	},
	{
		id = "pitch_008",
		kind = "PITCH",
		lines = {
			"Voltaic's got a battery supplier going public.",
			"Friends and family round, {AMOUNT}. You're family now.",
		},
		options = { { label = "HI FAMILY", act = "INVEST" }, { label = "DISOWN ME", act = "DECLINE" } },
	},
	{
		id = "pitch_009",
		kind = "PITCH",
		lines = { "Gold mine in the mountains. Real mountains. Real mine.", "Needs {AMOUNT} for a bigger shovel." },
		options = { { label = "BUY THE SHOVEL", act = "INVEST" }, { label = "PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_010",
		kind = "PITCH",
		lines = { "Oil well. My cousin's back yard. It gurgles.", "{AMOUNT} and you own the gurgle." },
		options = { { label = "OWN THE GURGLE", act = "INVEST" }, { label = "NO GURGLE", act = "DECLINE" } },
	},
	{
		id = "pitch_011",
		kind = "PITCH",
		lines = {
			"I'm starting a hedge fund that only trades on Tuesdays.",
			"Seed money: {AMOUNT}. Mondays are for rest.",
		},
		options = { { label = "I LOVE TUESDAY", act = "INVEST" }, { label = "HARD PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_012",
		kind = "PITCH",
		lines = {
			"Pen company. Just pens. But the pens are INCREDIBLE.",
			"Sell you this pen? No. Sell you the COMPANY. {AMOUNT}.",
		},
		options = { { label = "BUY THE PENS", act = "INVEST" }, { label = "GOT A PEN", act = "DECLINE" } },
	},
	{
		id = "pitch_013",
		kind = "PITCH",
		lines = {
			"Casino boat. International waters. Lawyers love it. Mostly.",
			"{AMOUNT} buys you a table and a captain's hat.",
		},
		options = { { label = "SET SAIL", act = "INVEST" }, { label = "STAY ASHORE", act = "DECLINE" } },
	},
	{
		id = "pitch_014",
		kind = "PITCH",
		lines = {
			"BananaCorp's opening a banana theme park.",
			"Pre-IPO shares for {AMOUNT}. Every ride is shaped like fruit.",
		},
		options = { { label = "GO BANANAS", act = "INVEST" }, { label = "SPLIT", act = "DECLINE" } },
	},
	{
		id = "pitch_015",
		kind = "PITCH",
		lines = {
			"Got a penny stock trading at a penny. It's worth two.",
			"That's a hundred percent, genius. {AMOUNT} gets you in.",
		},
		options = { { label = "DO THE MATH", act = "INVEST" }, { label = "KEEP IT", act = "DECLINE" } },
	},
	{
		id = "pitch_016",
		kind = "PITCH",
		caller = "A MAN CALLED DONNIE",
		lines = {
			"Donnie again. I'm doing a restaurant. For stockbrokers.",
			"Tables are desks. {AMOUNT} and your name's on the menu.",
		},
		options = { { label = "I'M IN", act = "INVEST" }, { label = "NO, DONNIE", act = "DECLINE" } },
	},
	{
		id = "pitch_017",
		kind = "PITCH",
		lines = { "Private jet time-share. You get the jet on Thursdays.", "{AMOUNT} up front. Thursdays are great." },
		options = { { label = "BOOK THURSDAY", act = "INVEST" }, { label = "I'LL DRIVE", act = "DECLINE" } },
	},
	{
		id = "pitch_018",
		kind = "PITCH",
		lines = { "Startup. It's a taxi app, but for boats. Boat hailing.", "{AMOUNT} and you're a founding investor." },
		options = { { label = "HAIL YES", act = "INVEST" }, { label = "NO THANKS", act = "DECLINE" } },
	},
	{
		id = "pitch_019",
		kind = "PITCH",
		lines = {
			"Stonk Industries is spinning off a division. I'm in the room.",
			"Pre-spinoff allocation: {AMOUNT}. Last seat at the table.",
		},
		options = { { label = "TAKE THE SEAT", act = "INVEST" }, { label = "STAND", act = "DECLINE" } },
	},
	{
		id = "pitch_020",
		kind = "PITCH",
		lines = { "Offshore wind farm. Very offshore. Like, extremely.", "{AMOUNT}. The wind's free. The farm isn't." },
		options = { { label = "WIRE IT", act = "INVEST" }, { label = "BLOW IT", act = "DECLINE" } },
	},
	{
		id = "pitch_021",
		kind = "PITCH",
		lines = {
			"Crypto mining rig in my garage. Heats the whole house.",
			"{AMOUNT} for a quarter share. Heat included.",
		},
		options = { { label = "SIGN ME UP", act = "INVEST" }, { label = "HARD PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_022",
		kind = "PITCH",
		lines = {
			"Brickhouse is flipping condos on the waterfront.",
			"The water's close. Closer every year. {AMOUNT} gets a unit.",
		},
		options = { { label = "OCEAN VIEW", act = "INVEST" }, { label = "PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_023",
		kind = "PITCH",
		lines = { "Racehorse. Named Bull Market. Never lost a race.", "Never ran one either. {AMOUNT} for a leg." },
		options = { { label = "BUY A LEG", act = "INVEST" }, { label = "WHOA THERE", act = "DECLINE" } },
	},
	{
		id = "pitch_024",
		kind = "PITCH",
		caller = "BOILER ROOM MANAGER",
		lines = {
			"My guys are pushing a stock at four PM. Big push. Forty phones.",
			"Get in first for {AMOUNT}, ride the push.",
		},
		options = { { label = "GET IN FIRST", act = "INVEST" }, { label = "NOT MY SCENE", act = "DECLINE" } },
	},
	{
		id = "pitch_025",
		kind = "PITCH",
		lines = { "Famous chef's opening a hot dog stand. Gold-leaf hot dogs.", "{AMOUNT}. It's a luxury dog." },
		options = { { label = "RELISH IT", act = "INVEST" }, { label = "HOLD THE DOG", act = "DECLINE" } },
	},
	{
		id = "pitch_026",
		kind = "PITCH",
		lines = {
			"Aerotyne is merging with something. Something big.",
			"I can't say what. {AMOUNT} and I can almost say.",
		},
		options = { { label = "TAKE MY MONEY", act = "INVEST" }, { label = "KEEP IT", act = "DECLINE" } },
	},
	{
		id = "pitch_027",
		kind = "PITCH",
		lines = {
			"I'm buying the naming rights to a stadium.",
			"Stonk Street Stadium. Needs {AMOUNT}. You get a free hot dog.",
		},
		options = { { label = "NAME IT", act = "INVEST" }, { label = "NO THANKS", act = "DECLINE" } },
	},
	{
		id = "pitch_028",
		kind = "PITCH",
		lines = {
			"Salvage op. Old pirate ship. Full of gold. Probably.",
			"{AMOUNT} for the diving gear. You keep the parrot.",
		},
		options = { { label = "ARR, I'M IN", act = "INVEST" }, { label = "WALK THE PLANK", act = "DECLINE" } },
	},
	{
		id = "pitch_029",
		kind = "PITCH",
		lines = { "Pre-IPO. The company doesn't have a name yet.", "Doesn't need one. {AMOUNT} and YOU name it." },
		options = { { label = "NAME IT", act = "INVEST" }, { label = "NAMELESS PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_030",
		kind = "PITCH",
		lines = {
			"Moonshot's drilling on the actual moon. Phase one is done.",
			"Phase one was a drawing. {AMOUNT} funds phase two.",
		},
		options = { { label = "TO THE MOON", act = "INVEST" }, { label = "STAY EARTH", act = "DECLINE" } },
	},
	{
		id = "pitch_031",
		kind = "PITCH",
		lines = { "Fitness club for traders. The treadmills face the tickers.", "{AMOUNT}. You run when stocks run." },
		options = { { label = "SIGN ME UP", act = "INVEST" }, { label = "I'LL WALK", act = "DECLINE" } },
	},
	{
		id = "pitch_032",
		kind = "PITCH",
		lines = {
			"Voltaic's building an electric yacht. Silent. Gorgeous.",
			"{AMOUNT} gets you on the waitlist AND the cap table.",
		},
		options = { { label = "CHARGE IT", act = "INVEST" }, { label = "PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_033",
		kind = "PITCH",
		caller = "YOUR COUSIN VINNIE",
		lines = { "Vinnie's got a car wash. A car wash is a gold mine.", "{AMOUNT} and you get free washes. For life." },
		options = { { label = "FOR VINNIE", act = "INVEST" }, { label = "NO, VINNIE", act = "DECLINE" } },
	},
	{
		id = "pitch_034",
		kind = "PITCH",
		lines = {
			"Bonds. Boring bonds. Nobody's excited. That's the trick.",
			"Put {AMOUNT} in the boring thing. Trust me.",
		},
		options = { { label = "GET BORING", act = "INVEST" }, { label = "TOO BORING", act = "DECLINE" } },
	},
	{
		id = "pitch_035",
		kind = "PITCH",
		caller = "THE CONSULTANT",
		lines = { "Art fund. We buy paintings, we hang 'em, they go up.", "Like stocks, but on a wall. {AMOUNT}." },
		options = { { label = "HANG IT", act = "INVEST" }, { label = "NOT ARTSY", act = "DECLINE" } },
	},
	{
		id = "pitch_036",
		kind = "PITCH",
		lines = {
			"An oil tanker's parked off the coast waiting for a buyer.",
			"We buy the whole tanker. {AMOUNT} a share. Crude is king.",
		},
		options = { { label = "BUY THE BOAT", act = "INVEST" }, { label = "NO THANKS", act = "DECLINE" } },
	},
	{
		id = "pitch_037",
		kind = "PITCH",
		lines = { "It's a vending machine. On a yacht. Only one in the harbour.", "Monopoly, baby. {AMOUNT}." },
		options = { { label = "I'M IN", act = "INVEST" }, { label = "OUT OF CHANGE", act = "DECLINE" } },
	},
	{
		id = "pitch_038",
		kind = "PITCH",
		lines = { "Gold-plated golf clubs. The Swiss can't get enough of 'em.", "{AMOUNT} for the first shipment." },
		options = { { label = "FORE!", act = "INVEST" }, { label = "HARD PASS", act = "DECLINE" } },
	},
	{
		id = "pitch_039",
		kind = "PITCH",
		lines = {
			"Dogz Coin is launching a Dogz Card. Pay with the dog.",
			"Early backer round: {AMOUNT}. Bark twice if you're in.",
		},
		options = { { label = "WOOF WOOF", act = "INVEST" }, { label = "BAD DOG", act = "DECLINE" } },
	},
	{
		id = "pitch_040",
		kind = "PITCH",
		lines = {
			"I don't pitch. I offer. This offer is {AMOUNT}.",
			"What's it for? Does it matter? It's an OFFER, {PLAYER}.",
		},
		options = { { label = "ACCEPT OFFER", act = "INVEST" }, { label = "WHAT'S IT FOR", act = "DECLINE" } },
	},

	---------------------------------------------------------------- FAVOR (30)
	{
		id = "favor_001",
		kind = "FAVOR",
		lines = { "I need {AMOUNT} till Friday. Friday I'll owe you big.", "Big favours. Floor-changing favours." },
		options = { { label = "PAY HIM", act = "PAY" }, { label = "NO WAY", act = "REFUSE" } },
	},
	{
		id = "favor_002",
		kind = "FAVOR",
		lines = {
			"If anyone asks, I was at your office all day yesterday.",
			"Back me up and toss me {AMOUNT} for lunch. I owe you one.",
		},
		options = { { label = "COVER FOR HIM", act = "PAY" }, { label = "NOPE", act = "REFUSE" } },
	},
	{
		id = "favor_003",
		kind = "FAVOR",
		caller = "SWISS BANKER",
		lines = { "A client needs {AMOUNT} bridged. Temporarily.", "He will be... very grateful. Swiss grateful." },
		options = { { label = "BRIDGE IT", act = "PAY" }, { label = "NEIN", act = "REFUSE" } },
	},
	{
		id = "favor_004",
		kind = "FAVOR",
		lines = {
			"My kid wants an internship. At your firm. Today.",
			"Put {AMOUNT} in his signing bonus and I'll repay you in tips.",
		},
		options = { { label = "HIRE THE KID", act = "PAY" }, { label = "NOT HIRING", act = "REFUSE" } },
	},
	{
		id = "favor_005",
		kind = "FAVOR",
		lines = {
			"Bail me out. Not jail. The boat's stuck on a sandbar.",
			"{AMOUNT} for a tow. I will never forget this.",
		},
		options = { { label = "SEND THE TOW", act = "PAY" }, { label = "ENJOY THE SAND", act = "REFUSE" } },
	},
	{
		id = "favor_006",
		kind = "FAVOR",
		caller = "A MAN CALLED DONNIE",
		lines = { "Donnie needs a loan. Donnie's good for it.", "{AMOUNT}. Donnie remembers who helped Donnie." },
		options = { { label = "FOR DONNIE", act = "PAY" }, { label = "SORRY DONNIE", act = "REFUSE" } },
	},
	{
		id = "favor_007",
		kind = "FAVOR",
		lines = {
			"Lend me the firm's name for one meeting. Just the name.",
			"Plus {AMOUNT} for the lunch. Doors will open. Big doors.",
		},
		options = { { label = "DO IT", act = "PAY" }, { label = "NOT A CHANCE", act = "REFUSE" } },
	},
	{
		id = "favor_008",
		kind = "FAVOR",
		lines = {
			"I lost a bet to a guy who doesn't lose bets.",
			"Cover {AMOUNT} and I'll introduce you. He's very connected.",
		},
		options = { { label = "COVER IT", act = "PAY" }, { label = "YOUR BET", act = "REFUSE" } },
	},
	{
		id = "favor_009",
		kind = "FAVOR",
		lines = {
			"Hold a briefcase for me? Don't open it. It's just papers.",
			"And front me {AMOUNT} for the courier. You're a doll.",
		},
		options = { { label = "HOLD IT", act = "PAY" }, { label = "NO BRIEFCASE", act = "REFUSE" } },
	},
	{
		id = "favor_010",
		kind = "FAVOR",
		lines = { "A reporter's writing about your firm. I can make it nice.", "Nice costs {AMOUNT}. Mean is free." },
		options = { { label = "MAKE IT NICE", act = "PAY" }, { label = "PRINT IT", act = "REFUSE" } },
	},
	{
		id = "favor_011",
		kind = "FAVOR",
		lines = {
			"I need a character reference for my broker licence.",
			"Say I'm honest. And wire {AMOUNT} for the filing fee.",
		},
		options = { { label = "HE'S HONEST", act = "PAY" }, { label = "IS HE THOUGH", act = "REFUSE" } },
	},
	{
		id = "favor_012",
		kind = "FAVOR",
		lines = {
			"Buy a table at my charity gala. It's for charity.",
			"{AMOUNT} a plate. Very important people. Very small plates.",
		},
		options = { { label = "BUY A TABLE", act = "PAY" }, { label = "I ATE", act = "REFUSE" } },
	},
	{
		id = "favor_013",
		kind = "FAVOR",
		caller = "GUY FROM THE YACHT",
		lines = { "The yacht's out of fuel and I'm out of cash.", "{AMOUNT}. I'll pay you back in yacht invitations." },
		options = { { label = "FUEL HIM UP", act = "PAY" }, { label = "START ROWING", act = "REFUSE" } },
	},
	{
		id = "favor_014",
		kind = "FAVOR",
		lines = {
			"My guy at the exchange needs new golf clubs.",
			"{AMOUNT} for the clubs. Your orders go through faster. Maybe.",
		},
		options = { { label = "BUY THE CLUBS", act = "PAY" }, { label = "NO WAY", act = "REFUSE" } },
	},
	{
		id = "favor_015",
		kind = "FAVOR",
		lines = { "Help me buy back my watch from the pawn shop.", "{AMOUNT}. It's a lucky watch. Luck is contagious." },
		options = { { label = "BUY THE LUCK", act = "PAY" }, { label = "BUY A NEW ONE", act = "REFUSE" } },
	},
	{
		id = "favor_016",
		kind = "FAVOR",
		lines = {
			"I know somebody who can keep you off TRAMP's bad list.",
			"Costs {AMOUNT}. Worth it the day he posts about you.",
		},
		options = { { label = "DO IT", act = "PAY" }, { label = "NOT A CHANCE", act = "REFUSE" } },
	},
	{
		id = "favor_017",
		kind = "FAVOR",
		caller = "UNCLE FRANK",
		lines = {
			"Need a job for my nephew. He's great. He's... enthusiastic.",
			"Plus {AMOUNT} for his suits. The kid needs suits.",
		},
		options = { { label = "SUIT HIM UP", act = "PAY" }, { label = "NO ROOM", act = "REFUSE" } },
	},
	{
		id = "favor_018",
		kind = "FAVOR",
		lines = { "Front me {AMOUNT} for the rent on my new office.", "When I'm big, you're first on my speed dial." },
		options = { { label = "PAY HIM", act = "PAY" }, { label = "NO WAY", act = "REFUSE" } },
	},
	{
		id = "favor_019",
		kind = "FAVOR",
		caller = "TIPSTER (PAYPHONE)",
		lines = { "I'm out of quarters. Wire me {AMOUNT}. I'll call back.", "When I call back, it'll be worth it." },
		options = { { label = "BUY QUARTERS", act = "PAY" }, { label = "COLLECT CALL", act = "REFUSE" } },
	},
	{
		id = "favor_020",
		kind = "FAVOR",
		lines = {
			"Pay my parking tickets. All of 'em. It's {AMOUNT}.",
			"Why? I park next to a guy from the SEC. We talk.",
		},
		options = { { label = "PAY THE TICKETS", act = "PAY" }, { label = "TAKE THE BUS", act = "REFUSE" } },
	},
	{
		id = "favor_021",
		kind = "FAVOR",
		lines = {
			"Backdate my order to yesterday. Tiny paperwork thing.",
			"Might cost you {AMOUNT} in fines. Gets you my whole rolodex.",
		},
		options = { { label = "DO IT", act = "PAY" }, { label = "NOT A CHANCE", act = "REFUSE" } },
	},
	{
		id = "favor_022",
		kind = "FAVOR",
		lines = {
			"Cover my tab at the steakhouse. It's {AMOUNT}. Long night.",
			"The guys I was with? You want to know those guys.",
		},
		options = { { label = "COVER THE TAB", act = "PAY" }, { label = "SPLIT IT", act = "REFUSE" } },
	},
	{
		id = "favor_023",
		kind = "FAVOR",
		lines = {
			"Sponsor my bowling team. We're called The Bulls.",
			"{AMOUNT} gets your logo on the shirts. Bowlers invest, pal.",
		},
		options = { { label = "STRIKE", act = "PAY" }, { label = "GUTTER BALL", act = "REFUSE" } },
	},
	{
		id = "favor_024",
		kind = "FAVOR",
		caller = "THE ACCOUNTANT",
		lines = {
			"Hire me. I'm between firms. Very between.",
			"Retainer's {AMOUNT}. I know where everybody's money is.",
		},
		options = { { label = "RETAIN HIM", act = "PAY" }, { label = "NO THANKS", act = "REFUSE" } },
	},
	{
		id = "favor_025",
		kind = "FAVOR",
		caller = "YOUR COUSIN VINNIE",
		lines = { "Vinnie's in a jam. Small jam. {AMOUNT} jam.", "Family helps family. Vinnie helps back." },
		options = { { label = "HELP VINNIE", act = "PAY" }, { label = "NOT AGAIN", act = "REFUSE" } },
	},
	{
		id = "favor_026",
		kind = "FAVOR",
		lines = {
			"Buy my old car. It's a classic. It's {AMOUNT}.",
			"Why? 'Cause the next guy I'd sell it to is your rival.",
		},
		options = { { label = "BUY THE CAR", act = "PAY" }, { label = "SELL IT THEN", act = "REFUSE" } },
	},
	{
		id = "favor_027",
		kind = "FAVOR",
		lines = { "I need someone to vouch for me with the Swiss.", "Vouch, and send {AMOUNT} as a sign of trust." },
		options = { { label = "VOUCH", act = "PAY" }, { label = "DON'T KNOW HIM", act = "REFUSE" } },
	},
	{
		id = "favor_028",
		kind = "FAVOR",
		lines = {
			"Lend me {AMOUNT} and your best suit. Big meeting tonight.",
			"If it goes well, I bring you the whole account.",
		},
		options = { { label = "LEND THE SUIT", act = "PAY" }, { label = "BUY YOUR OWN", act = "REFUSE" } },
	},
	{
		id = "favor_029",
		kind = "FAVOR",
		lines = {
			"Pay off my old business partner. He's loud.",
			"{AMOUNT} makes him quiet. Quiet is good for you too.",
		},
		options = { { label = "HUSH MONEY", act = "PAY" }, { label = "LET HIM YELL", act = "REFUSE" } },
	},
	{
		id = "favor_030",
		kind = "FAVOR",
		lines = {
			"Just trust me with {AMOUNT}. No reason. Trust exercise.",
			"Fall backwards, {PLAYER}. I'll catch you. Financially.",
		},
		options = { { label = "FALL BACKWARDS", act = "PAY" }, { label = "STAND UP", act = "REFUSE" } },
	},

	-------------------------------------------------------------- WARNING (30)
	{
		id = "warning_001",
		kind = "WARNING",
		lines = {
			"SEC's in your lobby. Or a guy in a blue suit. Same thing.",
			"Lie low. Or don't. I'm just the lobby.",
		},
		options = { { label = "LIE LOW", act = "ACT" }, { label = "IGNORE", act = "IGNORE" } },
	},
	{
		id = "warning_002",
		kind = "WARNING",
		caller = "SWISS BANKER",
		lines = { "Your account has been... noticed. By people.", "I would move some funds. Quietly. Today." },
		options = { { label = "MOVE FUNDS", act = "ACT" }, { label = "STAY PUT", act = "IGNORE" } },
	},
	{
		id = "warning_003",
		kind = "WARNING",
		lines = { "Crash coming. I can feel it in my knees.", "My knees have never been wrong. Hedge now." },
		options = { { label = "HEDGE", act = "ACT" }, { label = "BAD KNEES", act = "IGNORE" } },
	},
	{
		id = "warning_004",
		kind = "WARNING",
		lines = {
			"Auditors show up Monday. Tidy up whatever needs tidying.",
			"Not saying anything needs tidying. Just saying.",
		},
		options = { { label = "TIDY UP", act = "ACT" }, { label = "WE'RE CLEAN", act = "IGNORE" } },
	},
	{
		id = "warning_005",
		kind = "WARNING",
		lines = {
			"TRAMP's about to post. It's bad for everybody.",
			"Hedge your positions or lose your shirt. And your tie.",
		},
		options = { { label = "HEDGE", act = "ACT" }, { label = "KEEP THE TIE", act = "IGNORE" } },
	},
	{
		id = "warning_006",
		kind = "WARNING",
		lines = {
			"A reporter's been asking about your firm by name.",
			"{PLAYER}, they asked about you too. Keep your head down.",
		},
		options = { { label = "HEAD DOWN", act = "ACT" }, { label = "HEAD UP", act = "IGNORE" } },
	},
	{
		id = "warning_007",
		kind = "WARNING",
		lines = {
			"Feds are pulling phone records on the whole floor.",
			"Don't call anybody. Except me. I'm calling you. Bye.",
		},
		options = { { label = "GO QUIET", act = "ACT" }, { label = "KEEP DIALING", act = "IGNORE" } },
	},
	{
		id = "warning_008",
		kind = "WARNING",
		caller = "GUY FROM THE YACHT",
		lines = {
			"Coast guard boarded my boat asking about YOUR paperwork.",
			"Why is your paperwork on my boat? Hide stuff, pal.",
		},
		options = { { label = "HIDE STUFF", act = "ACT" }, { label = "NOT MY BOAT", act = "IGNORE" } },
	},
	{
		id = "warning_009",
		kind = "WARNING",
		caller = "RIVAL FIRM PARTNER",
		lines = {
			"Professional courtesy: my firm's filing a complaint on yours.",
			"Get your story straight. Or get a better story.",
		},
		options = { { label = "LAWYER UP", act = "ACT" }, { label = "BRING IT", act = "IGNORE" } },
	},
	{
		id = "warning_010",
		kind = "WARNING",
		lines = {
			"The market's about to drop like a piano off a roof.",
			"Hedge. Unless it's a cartoon piano. Those bounce.",
		},
		options = { { label = "HEDGE", act = "ACT" }, { label = "IT'S A CARTOON", act = "IGNORE" } },
	},
	{
		id = "warning_011",
		kind = "WARNING",
		lines = {
			"Somebody on your floor might be wearing a wire.",
			"Could be a tie clip. Could be a wire. Act natural.",
		},
		options = { { label = "ACT NATURAL", act = "ACT" }, { label = "IT'S A CLIP", act = "IGNORE" } },
	},
	{
		id = "warning_012",
		kind = "WARNING",
		lines = {
			"The Swiss are closing accounts. Nobody knows why.",
			"Pull your money before somebody pulls it for you.",
		},
		options = { { label = "PULL IT", act = "ACT" }, { label = "LEAVE IT", act = "IGNORE" } },
	},
	{
		id = "warning_013",
		kind = "WARNING",
		lines = {
			"Big fund's dumping everything at three PM. Everything.",
			"Get out or get flattened. Your call, chief.",
		},
		options = { { label = "GET OUT", act = "ACT" }, { label = "STAY FLAT", act = "IGNORE" } },
	},
	{
		id = "warning_014",
		kind = "WARNING",
		lines = { "Don't panic. But panic a little. The tax man's coming.", "Get your receipts in a box. A big box." },
		options = { { label = "BIG BOX", act = "ACT" }, { label = "NO PANIC", act = "IGNORE" } },
	},
	{
		id = "warning_015",
		kind = "WARNING",
		caller = "EX-EMPLOYEE (ANGRY)",
		lines = { "I told the SEC everything. Well. Some things.", "You might want a lawyer. Or two. Enjoy your day." },
		options = { { label = "LAWYER UP", act = "ACT" }, { label = "HE'S BLUFFING", act = "IGNORE" } },
	},
	{
		id = "warning_016",
		kind = "WARNING",
		lines = { "Rumour: the exchange halts trading after lunch.", "If you're leveraged, maybe don't be." },
		options = { { label = "CUT LEVERAGE", act = "ACT" }, { label = "STAY LEVERED", act = "IGNORE" } },
	},
	{
		id = "warning_017",
		kind = "WARNING",
		caller = "DOORMAN AT THE CLUB",
		lines = {
			"Guy at the club says a subpoena's got your firm's name on it.",
			"Guy at the club says a lot of things though. Your call.",
		},
		options = { { label = "LIE LOW", act = "ACT" }, { label = "IGNORE", act = "IGNORE" } },
	},
	{
		id = "warning_018",
		kind = "WARNING",
		lines = { "Market's too happy. Too happy is bad. Hedge.", "I've seen this movie. The ending is loud." },
		options = { { label = "HEDGE", act = "ACT" }, { label = "STAY HAPPY", act = "IGNORE" } },
	},
	{
		id = "warning_019",
		kind = "WARNING",
		lines = {
			"There's a van outside your building with no windows.",
			"Could be feds. Could be a florist. Lie low either way.",
		},
		options = { { label = "LIE LOW", act = "ACT" }, { label = "IT'S FLOWERS", act = "IGNORE" } },
	},
	{
		id = "warning_020",
		kind = "WARNING",
		lines = { "Your bank called me by mistake. They sounded nervous.", "Nervous banks, nervous money. Move some." },
		options = { { label = "MOVE SOME", act = "ACT" }, { label = "BANKS ARE FINE", act = "IGNORE" } },
	},
	{
		id = "warning_021",
		kind = "WARNING",
		caller = "OLD MAN FROM THE FLOOR",
		lines = {
			"Kid, the floor's got that smell. The bad smell.",
			"Last time it smelled like this, I lost a summer house. Hedge.",
		},
		options = { { label = "HEDGE", act = "ACT" }, { label = "OPEN A WINDOW", act = "IGNORE" } },
	},
	{
		id = "warning_022",
		kind = "WARNING",
		lines = { "Word is your phones are tapped. This call? Fine.", "Every call after this one? Careful." },
		options = { { label = "BE CAREFUL", act = "ACT" }, { label = "WHATEVER", act = "IGNORE" } },
	},
	{
		id = "warning_023",
		kind = "WARNING",
		lines = { "Compliance guy from HQ is flying in. Surprise visit.", "Surprise to you. Not to me. Tidy up." },
		options = { { label = "TIDY UP", act = "ACT" }, { label = "LET HIM COME", act = "IGNORE" } },
	},
	{
		id = "warning_024",
		kind = "WARNING",
		lines = {
			"Tanker traffic's jammed at the strait. Oil's about to go nuts.",
			"Hedge before the whole desk gets splashed.",
		},
		options = { { label = "HEDGE OIL", act = "ACT" }, { label = "STAY DRY", act = "IGNORE" } },
	},
	{
		id = "warning_025",
		kind = "WARNING",
		lines = { "I hear they're looking into trades on {ASSET}.", "If you touched it, un-touch it." },
		options = { { label = "UN-TOUCH IT", act = "ACT" }, { label = "HANDS ON", act = "IGNORE" } },
	},
	{
		id = "warning_026",
		kind = "WARNING",
		lines = { "Margin desk's about to call everybody. EVERYBODY.", "Cut your leverage before they cut it for you." },
		options = { { label = "CUT IT", act = "ACT" }, { label = "LET 'EM CALL", act = "IGNORE" } },
	},
	{
		id = "warning_027",
		kind = "WARNING",
		lines = {
			"Some guy's been taking photos of your office door.",
			"Tourist? Investigator? Tourist with a notepad? Lie low.",
		},
		options = { { label = "LIE LOW", act = "ACT" }, { label = "SMILE, WAVE", act = "IGNORE" } },
	},
	{
		id = "warning_028",
		kind = "WARNING",
		caller = "UNKNOWN NUMBER",
		lines = { "You don't know me. I don't know you. Crash at noon.", "Or one. Noon-ish. Hedge." },
		options = { { label = "HEDGE", act = "ACT" }, { label = "WHO IS THIS", act = "IGNORE" } },
	},
	{
		id = "warning_029",
		kind = "WARNING",
		lines = { "TRAMP just called the SEC 'weak'. Now they gotta look tough.", "On somebody. Maybe you. Lie low." },
		options = { { label = "LIE LOW", act = "ACT" }, { label = "NOT ME", act = "IGNORE" } },
	},
	{
		id = "warning_030",
		kind = "WARNING",
		lines = {
			"Big crash. Tomorrow. Or next week. Soon. It's coming.",
			"I've said this every day for eleven years. Today I mean it.",
		},
		options = { { label = "BATTEN DOWN", act = "ACT" }, { label = "SURE, BUDDY", act = "IGNORE" } },
	},

	------------------------------------------------------------- WILDCARD (30)
	{
		id = "wildcard_001",
		kind = "WILDCARD",
		lines = {
			"Party on the yacht tonight. Everybody who matters.",
			"{PLAYER}, you're on the list. Plus-one costs {AMOUNT}.",
		},
		options = { { label = "I'M THERE", act = "ACCEPT" }, { label = "RAIN CHECK", act = "DECLINE" } },
	},
	{
		id = "wildcard_002",
		kind = "WILDCARD",
		lines = {
			"Hey Marty, forget {ASSET}, we're going the other way-",
			"Wait. You're not Marty. Forget you heard that.",
		},
		options = {
			{ label = "USE THAT", act = "ACCEPT" },
			{ label = "FORGET IT", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_003",
		kind = "WILDCARD",
		lines = { "I'm selling a boat. It's a great boat. It floats a lot.", "{AMOUNT}. I'll throw in the anchor." },
		options = {
			{ label = "BUY THE BOAT", act = "ACCEPT" },
			{ label = "NO BOAT", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_004",
		kind = "WILDCARD",
		caller = "RIVAL FIRM PARTNER",
		lines = {
			"Your best trader's been talking to us. Just saying.",
			"Or we could merge. Lunch? My treat. Your wallet.",
		},
		options = { { label = "DO LUNCH", act = "ACCEPT" }, { label = "BACK OFF", act = "DECLINE" } },
	},
	{
		id = "wildcard_005",
		kind = "WILDCARD",
		lines = {
			"Radio contest! Name today's hottest ticker, win big!",
			"Small entry fee of {AMOUNT}. You feeling lucky?",
		},
		options = {
			{ label = "ENTER", act = "ACCEPT" },
			{ label = "NOT LUCKY", act = "DECLINE" },
			{ label = "CHANGE STATION", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_006",
		kind = "WILDCARD",
		caller = "GUY FROM THE STEAKHOUSE",
		lines = {
			"Your guys left a tab and a trophy here last night.",
			"Want the trophy back? {AMOUNT}. It's a big trophy.",
		},
		options = { { label = "GET TROPHY", act = "ACCEPT" }, { label = "KEEP IT", act = "DECLINE" } },
	},
	{
		id = "wildcard_007",
		kind = "WILDCARD",
		lines = {
			"I'm a motivational speaker. I'll yell at your floor for an hour.",
			"{AMOUNT}. Productivity through the roof. Or they cry.",
		},
		options = {
			{ label = "BOOK HIM", act = "ACCEPT" },
			{ label = "WE'RE MOTIVATED", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_008",
		kind = "WILDCARD",
		lines = {
			"Hi sweetie, it's your mother. Why don't you ever call?",
			"Also your uncle says buy {ASSET}. Love you. Eat something.",
		},
		options = { { label = "LISTEN TO UNCLE", act = "ACCEPT" }, { label = "LOVE YOU, BYE", act = "DECLINE" } },
	},
	{
		id = "wildcard_009",
		kind = "WILDCARD",
		caller = "GUY IN A TRACKSUIT",
		lines = {
			"Office chair race. Your floor versus ours. Winner takes {AMOUNT}.",
			"Our wheels are greased. Just so you know.",
		},
		options = {
			{ label = "YOU'RE ON", act = "ACCEPT" },
			{ label = "CHICKEN OUT", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_010",
		kind = "WILDCARD",
		lines = {
			"I'm writing a movie about your firm. You're the hero.",
			"Or the villain. Depends. Producer credit's {AMOUNT}.",
		},
		options = { { label = "ROLL CAMERA", act = "ACCEPT" }, { label = "NO CREDIT", act = "DECLINE" } },
	},
	{
		id = "wildcard_011",
		kind = "WILDCARD",
		lines = {
			"A chimp picked stocks for a year and beat the market.",
			"The chimp is available to rent. {AMOUNT} a day.",
		},
		options = {
			{ label = "HIRE THE CHIMP", act = "ACCEPT" },
			{ label = "NO CHIMPS", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_012",
		kind = "WILDCARD",
		lines = {
			"Rival firm's throwing a party tonight. You're not invited.",
			"I can get you in through the kitchen. Wanna crash it?",
		},
		options = { { label = "CRASH IT", act = "ACCEPT" }, { label = "STAY HOME", act = "DECLINE" } },
	},
	{
		id = "wildcard_013",
		kind = "WILDCARD",
		lines = {
			-- THE RESKIN (2026-10-11): cider, not champagne; the beat is the same
			"Sparkling cider delivery. Two hundred bottles. Who ordered this?",
			"Somebody signed your name. Keep it or send it back?",
		},
		options = {
			{ label = "KEEP IT", act = "ACCEPT" },
			{ label = "SEND IT BACK", act = "DECLINE" },
			{ label = "NOT MY NAME", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_014",
		kind = "WILDCARD",
		caller = "LIMO DRIVER",
		lines = {
			"There's a limo outside with your name on a sign.",
			"Driver says hop in. Nobody knows who sent it. I'm the driver.",
		},
		options = { { label = "HOP IN", act = "ACCEPT" }, { label = "I'LL WALK", act = "DECLINE" } },
	},
	{
		id = "wildcard_015",
		kind = "WILDCARD",
		caller = "MYSTERY LADY",
		lines = { "A mutual friend says you're the one to meet.", "Dinner. Tonight. Bring your checkbook, darling." },
		options = {
			{ label = "SEE YOU THERE", act = "ACCEPT" },
			{ label = "BUSY TONIGHT", act = "DECLINE" },
			{ label = "WHICH FRIEND", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_016",
		kind = "WILDCARD",
		caller = "SWISS BANKER",
		lines = {
			"Some clients would like to play golf with you. Tomorrow. Early.",
			"Bring clubs. Bring a checkbook. Bring good manners.",
		},
		options = { { label = "TEE IT UP", act = "ACCEPT" }, { label = "I DON'T GOLF", act = "DECLINE" } },
	},
	{
		id = "wildcard_017",
		kind = "WILDCARD",
		lines = { "Guy wants to sell you a racehorse. The horse is on the phone.", "*neigh* ...he says {AMOUNT}." },
		options = {
			{ label = "BUY THE HORSE", act = "ACCEPT" },
			{ label = "NEIGH", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_018",
		kind = "WILDCARD",
		lines = {
			"TRAMP's people here. He wants to visit your trading floor.",
			"Big photo op. Big crowd. Big chaos. Yes or no?",
		},
		options = { { label = "ROLL OUT RUG", act = "ACCEPT" }, { label = "NOT TODAY", act = "DECLINE" } },
	},
	{
		id = "wildcard_019",
		kind = "WILDCARD",
		lines = {
			"Pizza for the whole floor. Already paid. By 'a fan'.",
			"Should I bring it up or leave it with security?",
		},
		options = { { label = "BRING IT UP", act = "ACCEPT" }, { label = "LEAVE IT", act = "DECLINE" } },
	},
	{
		id = "wildcard_020",
		kind = "WILDCARD",
		lines = { "I'm a psychic. Your desk has bad energy.", "I can fix it with crystals. {AMOUNT} for the crystals." },
		options = {
			{ label = "FIX MY DESK", act = "ACCEPT" },
			{ label = "DESK IS FINE", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_021",
		kind = "WILDCARD",
		lines = {
			"This is a TV show! You're live on air! Say something bold!",
			"Quick, give the audience your hottest stock pick!",
		},
		options = { { label = "GO ON AIR", act = "ACCEPT" }, { label = "NO COMMENT", act = "DECLINE" } },
	},
	{
		id = "wildcard_022",
		kind = "WILDCARD",
		caller = "RIVAL FIRM PARTNER",
		lines = {
			"Let's swap desks for a day. Your floor, my floor.",
			"Loser buys the winner a steak dinner. A {AMOUNT} steak.",
		},
		options = { { label = "DEAL", act = "ACCEPT" }, { label = "NO DEAL", act = "DECLINE" } },
	},
	{
		id = "wildcard_023",
		kind = "WILDCARD",
		lines = {
			"Guy's selling a gold-plated phone. For your desk.",
			"Rings louder than anyone's. {AMOUNT}. Status symbol.",
		},
		options = {
			{ label = "BUY THE PHONE", act = "ACCEPT" },
			{ label = "MINE RINGS FINE", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_024",
		kind = "WILDCARD",
		lines = {
			"Hello? Is this the pizza place? I want a large.",
			"...Wait. Stockbroker? Can you buy me something? Anything?",
		},
		options = { { label = "TAKE THE ORDER", act = "ACCEPT" }, { label = "WRONG NUMBER", act = "DECLINE" } },
	},
	{
		id = "wildcard_025",
		kind = "WILDCARD",
		lines = {
			"A magazine wants you on the cover. 'Hottest Broker Alive'.",
			"Photoshoot's today. Costume is a bull suit.",
		},
		options = { { label = "WEAR THE BULL", act = "ACCEPT" }, { label = "NO BULL", act = "DECLINE" } },
	},
	{
		id = "wildcard_026",
		kind = "WILDCARD",
		lines = {
			"Found your wallet in a taxi. Finder wants a reward.",
			"Says {AMOUNT} is fair. The wallet has your lucky penny.",
		},
		options = {
			{ label = "PAY REWARD", act = "ACCEPT" },
			{ label = "KEEP IT", act = "DECLINE" },
			{ label = "NOT MY WALLET", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_027",
		kind = "WILDCARD",
		lines = {
			"Karaoke bar here. Your floor booked the back room tonight.",
			"Or did they? Somebody's gotta sing the closing bell song.",
		},
		options = { { label = "WE'LL BE THERE", act = "ACCEPT" }, { label = "CANCEL IT", act = "DECLINE" } },
	},
	{
		id = "wildcard_028",
		kind = "WILDCARD",
		lines = {
			"This is the zoo. A monkey got out wearing your firm's badge.",
			"Should we send him back, or is he trading for you now?",
		},
		options = {
			{ label = "HE'S HIRED", act = "ACCEPT" },
			{ label = "SEND HIM BACK", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
	{
		id = "wildcard_029",
		kind = "WILDCARD",
		caller = "SHADY GUY",
		lines = {
			"Found your firm's name in an old ledger. Some pages missing.",
			"Want the ledger? {AMOUNT}. Or I sell it to the reporters.",
		},
		options = { { label = "BUY THE LEDGER", act = "ACCEPT" }, { label = "SELL IT THEN", act = "DECLINE" } },
	},
	{
		id = "wildcard_030",
		kind = "WILDCARD",
		lines = {
			"A chess master wants to play you for {AMOUNT}.",
			"Speed chess. On the trading floor. During market hours.",
		},
		options = {
			{ label = "SET THE BOARD", act = "ACCEPT" },
			{ label = "I PLAY CHECKERS", act = "DECLINE" },
			{ label = "HANG UP", act = "IGNORE" },
		},
	},
} :: { Call }

return PhoneCalls
