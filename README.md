# Stonk Street

A 4-player co-op Roblox game. You and your friends are hopeless traders sharing **one bank account**, racing a quota that rises every day before the firm collapses.

Each day lasts 5 minutes. In that time you:
- read the news;
- watch live charts;
- make leveraged trades.

Between days you spend the shared bank on shady items: market manipulation and insider tips. Every shady move raises **Heat**, and when Heat maxes out, the police walk out of the elevator. Random market events flip everything without warning.

## What's in here

- **The full design:** `DESIGN.md`.
- **Tuning:** all tuning numbers live in `src/shared/Config.luau`.
- **Server systems (`src/server/Services/`), including:**
  - the market;
  - the shared bank;
  - Heat and arrests;
  - news and events;
  - NPCs and office comedy beats;
  - mini-games such as desk golf;
  - inventory;
  - a dev panel.
- **Tests:** a test suite under `src/server/Dev/Tests/`, and validation scripts in `tools/`.
- **Design docs:** `docs/` (design system, outfits, minigolf design, monetization, analytics).
- **Working notes:** `docs/notes/` holds the dated playtest notes, fixes, audits and handoffs, including `ISSUES.md`.

Synced into Studio with Rojo. See `ROJO.md`.

## Where the idea came from

Stonk Street was inspired by a short gameplay video of another trading-office game, Broke Street. I liked the idea and made my own game with my own twist on it. Early on I used still frames from that video as a visual reference for the office and its screens; they aren't included here, and `reference/FRAMES.md` describes what each one showed.

What I built on top of that idea:
- the co-op quota structure and the shared bank;
- the Heat and police system;
- the market simulation and random events;
- the mini-games, NPCs, pranks, the shop and saving;
- the test suite.

The code and older notes still use "BrokeStreet" as a working name (in folder and module names such as `BrokeStreet_Map`); the published game is Stonk Street.

## About the names in the notes

I designed, directed and playtested Stonk Street and built it with AI coding assistants. The AI account I used is registered under a family member's name, so the assistants called "the owner" by that name, and "she", in the notes they wrote. Before publishing, I replaced the name with mine. Where an older note says "she" about the owner, it means me. Other uses of "she" refer to in-game characters such as Vera.
