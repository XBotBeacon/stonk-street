# Badges — setup for the owner (S2, 2026-10-05)

The code is finished and inert. Every badge in `Config.BADGES`
(`src/shared/ConfigLate.luau`, the S2 block at the end) has `id = 0`, and a
badge with id 0 is never awarded.

**The game already records who earned what.** When you paste a real id in,
everyone who earned that badge before is given it on their next join. Nothing
is lost by creating them later.

## How to add one

1. Creator Dashboard → the experience → **Monetization → Badges → Create a Badge**.
   Roblox allows a few free badges per day. After that, each one costs Robux.
2. Fill in the name and description from the table below. Upload a 512×512
   icon. Roblox crops it to a circle, so keep the subject in the middle.
3. Copy the badge's **ID** (the number in its URL).
4. In `src/shared/ConfigLate.luau`, find the row with that `key` and change
   `id = 0` to the number. Do not change the `key`: profiles store it.
5. Test it in a live server, not in Studio. Studio cannot award badges.

## The thirteen

| key | Name | Description | When it is earned | Icon idea |
|---|---|---|---|---|
| WELCOME | First Day of Work | Joined the firm. Nobody checked the references. | first join (also given to everyone already playing) | a visitor lanyard on navy, gold clip |
| FIRST_DAY | Made Quota | Survived a trading day. The number was met. Just. | first day survived (lifetime stats) | a gold tick over a quota bar that only just clears the line |
| SEVEN_QUOTAS | A Full Week | Met quota on seven days in total. The firm has started to expect it. | 7 days survived in total | seven gold tally marks on a desk calendar |
| LIQUIDATED | Margin of Error | Had a position liquidated. The desk kept the stake. That is what the desk does. | one of your positions is liquidated | a red candle falling off the bottom of the frame |
| ARRESTED | Assisting With Enquiries | Taken out of the office in handcuffs. The lift was on time for once. | you reach the jail beat of an arrest | gold handcuffs hanging off an elevator call button |
| LEAVING_DO | The Leaving Do | Cashed out a run at the last bell. Somebody brought a cake. | you are in the server when a run cashes out | a sheet cake with one candle and "GOOD LUCK" iced crooked |
| HUNDRED_X | Times One Hundred | Closed a x100 trade in profit. Compliance would like a word. | you close a x100 position for a profit | "x100" in gold on a red warning triangle |
| GG_EZ | Somebody Said It | Said GG FRICKING EZ on the floor. Somebody told them not to. | you press SAY IT after a big win | a speech bubble with "GG", a gold crown tilted on it |
| MET_VERA | It's Me | Met Vera properly. The assistant is still installed. | Vera's face goes wrong on your terminal | the smiley yellow assistant, one eye slightly wrong |
| BOSS_DEFEATED | Margin Call Defeated | Beat a margin call. It will be back. | you win a margin-call boss fight | an empty red health bar with a gold "0" |
| BULL_RUB | For Luck | Rubbed the bull. The bull did not comment. | you rub the brass bull | the brass bull, its nose polished brighter than the rest |
| STREAK_7 | Seven Mornings | Came in seven days in a row. HR has noted the attendance. | a 7-day login streak | a punch card with seven gold holes |
| RANK_VP | Vice President | Promoted to Vice President. There are four hundred of them. | career rank reaches Vice President | a brass door plate reading "VICE PRESIDENT" |

The first five and STREAK_7 / RANK_VP are also checked against your saved
stats on every join, so long-time players get them without doing anything.
The rest are counted from the moment this build goes live.

## Related things that need you (not badges)

- **Group reward (JOIN THE GROUP).** Members of group OWNER_GROUP_ID can wear
  *The Company Lanyard*. It has their name and career rank printed on the card.
  Nothing to set up. Optionally, mention it in the group's description.
- **Invites.** INVITE in the lobby uses Roblox's own invite prompt. It works in
  live servers only. Studio cannot send invites.
- **Weekly boards.** New OrderedDataStores named
  `BrokeStreetWeek_v1_solo_<YYYY>W<WW>` / `..._group_...`, one per ISO week
  (UTC, the week starts on Monday). There is nothing to create. Old weeks stay
  in storage. Clean them up later if storage ever matters.
