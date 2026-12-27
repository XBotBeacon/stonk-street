# Promo clips and sound ids (2026-10-04)

## Moments to capture for TikTok / Shorts / Reels
Vertical, hook in the first 2 s, one joke per clip, record with 3–4 friends.

1. Liquidation: bullet time → limp → dragged to the lift by the ankles, still typing. "me after one (1) 100x trade"
2. GG FRICKING EZ: press SAY IT, get punished instantly; a friend yelling "don't say it".
3. ANOTHER MANGO: the floor laughing for 12 s.
4. THE SNAP: storm rise, four snaps, gold suit — an outfit-transition edit.
5. FIRE DRILL: refusing to leave, carried out limp, still trading.
6. TEXT FROM A: the phone buzz, everyone all in, "A has changed their number."
7. THE PUMP: arms grow with your own ticker, deflate on the dump. "my portfolio and my gains"
8. THE SNEEZE: the desk flips. Reaction clip.
9. GRR MONDAYS: the teddy bear's photo and the FACEPLATE post. "first day at the firm"
10. THE ELEVATOR: ten silent seconds, "Good talk."
11. BOSS FIGHT: beating the margin call with seconds left.
12. THE GROUP PHOTO: the wall photo, everyone captioned with their worst trade.
13. The arrest at heat 90 and the mugshot.
14. THE MONEY BELT / THE BURN: "how I really got rich".

## Wired sounds (2026-10-04)

All tuning is in `Config.SOUND_BANK` (trim = start-stop in the file, volume,
fade, loop, range) and `Config.SOUND_USE` (which moment plays which sound;
set a key to `false` to silence it, or point it at another name). Played by
`shared/SoundBank.luau`. Every one is in `SoundService.BS_SFX`, which each
player's SOUND EFFECTS slider controls on their own machine. Click any of
them in the dev panel: NEW tab, SOUNDBOARD (untrimmed, global).

**2026-10-05: global by default.** The owner: sounds "seem like they're
coming from random places". A bank sound is now played with NO 3D (no
panning, no distance roll-off) unless its bank entry says `positional =
true`. Three kinds, set in `Config.SOUND_PLAY`:
- **global** — everyone hears it at its volume (server: `Workspace.BS_BankSounds`; client: `SoundService.BS_BankSounds`).
- **personal** (`SOUND_PLAY.PERSONAL`) — about one player's body: they hear it at full volume, everyone else at `OTHERS` (0.45), both global, each in their own PlayerGui (no double play).
- **private** (`SOUND_PLAY.PRIVATE`, and every client-played sound) — that player only.
- **positional** — only the desk phone and the forklift, with `near` 45 / 50 studs of full volume so they are never faint.

| sound | event | trim (s) | volume | where |
|---|---|---|---|---|
| sneeze | THE SNEEZE; the blast lands `BODIES.SNEEZE.PEAK` = 0.85 s in | whole (2.33) | 0.9 | global (from the sneezer) |
| thud-impact | the SNEEZE desk landing; the crawl's drop; a carry put-down; the fire drill put-down | 0-1.2, fade 0.3 | 0.8 | the desk: global / a body: personal (that player full, others 0.45) |
| record-scratch | a liquidation, then 0.45 s (`SCRATCH_LEAD`) before BULLET TIME | whole (0.94) | 0.8 | personal: the liquidated player full, others 0.45 |
| slow-swoosh | BULLET TIME | whole (3.08) | 0.8 | personal: the liquidated player full, others 0.45 |
| roblox-death | the liquidated body dropping into the ragdoll | 0.45-1.0 | 0.8 | personal: the liquidated player full, others 0.45 |
| ouch / ouch-oof / bark-fart | a banana peel slip, 4 : 4 : 2 (bark-fart 20%) | whole / 0-1.6 fade 0.2 / whole | 0.8 | personal: the one who slipped full, others 0.45 |
| ringing-phone | the desk phone: twice, then `RING_PAUSE` 1.6 s | 0-2.1 (the ring; the rest is silence) | 0.8 | **positional**, the handset (near 45, range 220): which desk is ringing is the point |
| mog-song | walk-up: the MANGO intern walking up (stopped 0.4 s before his line), THE GLOW UP, THE SNAP rise (`MOG_EVENTS`) | 0-7, fade 1.2 | 0.55 | global |
| get-another-mango | ANOTHER MANGO: his line; the bubble shows 0.15 s in | 0-1.2, fade 0.2 | 1.0 | global |
| crowd-laughter | ANOTHER MANGO: 3 plays at 0, 3.2, 7.0 s into the laugh, pitch ±8% | whole (4.52) | 0.55 | global (three different NPCs logged as the source) |
| grr-mondays | GRR MONDAYS: the FACEPLATE post going up | whole (5.29) | 1.0 | global, each player's phone (client) |
| camera | the bear's two photos; THE GROUP PHOTO flash | whole (0.88) | 0.8 | global |
| woosh | FACEPLATE SEND (client); each SNAP outfit change | whole (0.33) | 0.7 | global (the phone: client; the SNAP: server) |
| verity-greeting | VERA arriving | 0-6.6, fade 0.6 | 0.8 | global |
| drumroll / war-drums | THE CHIMP and THE CHIMP BAND coming out of the lift, 3 : 1 | 3.4-8.9 fade 0.4 / 0-5 fade 1.0 | 0.6 / 0.55 | global |
| chest-thump | THE CHEST THUMP: once per chant, cut to the mentor's 14 s; the CHEST THUMP emote, cut to its 5 s | 0-14, fade 1.5 | 0.7 | global |
| gg-ez | GG FRICKING EZ: SAY IT pressed | whole (7.20) | 0.8 | global (everyone) |
| smoke-detector | FIRE DRILL alarm, looped with a 0.25 s gap until the drill ends | 0-0.8 | 0.45 | global (the alarm is everywhere) |
| siren-whorn | THE BURN: the fire department's ladder | 1.5-7.5, fade 1.5 | 0.6 | global |
| forklift | THE MONEY PILE: while it drives and tips; off when he climbs down | looped (a reversing beeper) | 0.5 | **positional**, the forklift seat (near 50, range 220): a moving thing; the beep says where |
| fairy-dust | THE GLOW UP aura | 0-3, fade 0.8 | 0.6 | global |
| air-horn | THE PUMP: the top of the rally (as the dump starts) | whole (1.72) | 0.6 | global |
| larp-song | under SCREENSHOT, JET SET, RENTAL, BOXES, COURSE, FOLLOWERS, THE EDIT, MONEY BELT, THE BURN; one at a time; cut to the stunt (`LARP_STUNTS`), never looped | whole (9.03) or the stunt's length, fade 1.5 | 0.35 | global |
| applepay | a Robux purchase going through (client) | whole (1.41) | 0.7 | private, the buyer (client) |
| audiojoiner | THE MONEY BELT's last stack (a cash register) | whole (2.43) | 0.7 | global |
| gta-notification | TEXT FROM A: both texts' buzz | whole (0.86) | 0.8 | private, your phone (client) |
| notification | REPLY ALL: each email arriving | 0-1.5, fade 0.5 | 0.6 | global, every terminal (client, each plays its own) |
| what-a-good-boy | **PROPOSED**: THE HR MEETING, as HR puts the I WAS HEARD sticker on | whole (1.68) | 0.9 | private: the player in the HR room only (the glass room: nobody else can hear) |
| corporate-lofi | background music on the trading floor (GAME place) | looped (108.98) | 0.25 x MUSIC | client, ducked to 50% under the long sounds, silent in settlement / debrief / the end |
| woofWoof | the MENU / lobby music | looped (106.94) | 0.3 x MUSIC | client |

Not wired (soundboard only): ding, censored-name, pvz-newspaper,
rihanna-rude-boy (did not load; a commercial song, never wired),
elevator-music and typing (did not load on 2026-10-04; their wiring is in
place: set `SOUND_USE.ELEVATOR_RIDE = "elevator-music"` /
`SOUND_USE.FACEPLATE_TYPING = "typing"` once they load).

Silent slots (id 0): `SOUND_BANK.BOSS_MUSIC` (looped while the boss bar is
up, client), `SOUND_BANK.BGM` (spare), SNAP `THUNDER_ID`, PUMP `HISS_ID`,
chant `HUM_ID` / `BELL_ID`.

## Sound slots already in Config (0 = silent)
- `SOUNDS.SNEEZE_ID` — the sneeze (now the bank's "sneeze")
- `STUNTS.FLEX.SNAP.THUNDER_ID` — THE SNAP thunder
- `STUNTS.FLEX.THE_PUMP.HISS_ID` — arms deflating
- `MECHANICS.CHANT.HUM_ID`, `BELL_ID` — chant emotes
- `MECHANICS.CHANT.THUMP_ID`, `DRUM_ID` — optional (fall back to a desk thud)
- `MECHANICS.VERA.SONG_ID` — Vera's arrival (now the bank's "verity-greeting")

## Sounds worth adding next
Fire alarm loop · crowd laughing · camera shutter + flash · phone buzz + text
ping · slip squeak + body thud · slow-mo whoosh · boss-fight hits + victory
sting · printer jam crunch · elevator muzak · cha-ching · fire whoosh +
fire-truck horn · forklift reverse beeps · glow-up shimmer · typing + "sent"
whoosh · record scratch on liquidation.

Use Creator Store sounds (licensed for Roblox) or your own. Do not upload
someone else's song (e.g. "It's Me, It's Verity") without the creator's
permission. Every id is verified with `PreloadAsync` + `TimeLength > 0`
before it is switched on.
