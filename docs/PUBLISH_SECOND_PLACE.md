# Switching on real matchmaking

> **STATUS 2026-09-29: DONE in code.** The GAME place is **131847111382039**
> (same experience, GameId 10768166472, an identical copy of Broke Street).
> `Config.PLACES.GAME` is set and `Config.STUDIO_ROLE = "AUTO"`, so each place
> takes its own role in Studio. What is left is **publishing both places** and
> the live check at the bottom of this file — Studio can never teleport, so the
> round trip can only be proven on Roblox.

## What changed with the second place (2026-09-29)

- **Launch tickets.** START reserves the GAME server and writes a ticket
  (difficulty + roster) to MemoryStore `BrokeStreetLaunch_v1` under the new
  server's PrivateServerId. The GAME server reads it on arrival. TeleportData is
  only the fallback now, because it is carried by the client.
- **No auto-start in live GAME servers.** It used to fire 2 s after boot, before
  the party landed, and silently threw away the difficulty the lobby chose.
- **Save handoff.** Each player's profile is saved and its lock released
  *before* the teleport (`Save:handoff`), and taken back if the teleport fails
  (`Save:reclaim`). This also exposed and fixed a real bug: `Save:_write` never
  released a lock at all (`release and nil or {...}` is always the table), so
  every join waited ~5 s and then stole the lock.
- **Failed teleports** (`TeleportInitFailed`) retry up to 3 times with the same
  options; after that the menu runs the day locally ("the lift is stuck").
- **The trip home.** When a run ends in the GAME place, everyone is teleported
  back to the MENU together after `Config.PARTY.RETURN_HOLD` seconds, behind a
  BACK TO THE LOBBY card (`client/Travel.client.luau`). A player who lands in an
  unreserved GAME server is sent to the menu too.
- **Studio runs never count.** Every Studio run is dev-tainted by default
  (`Config.DEV.STUDIO_RUNS_COUNT = false`): no Cash, no history, no leaderboard.

## Live check (after publishing both places)

1. Publish **both** places (Broke Street and the Floor place). Both must carry
   the same code — publish each after syncing.
2. Experience settings → Security: **Enable Studio Access to API Services** on.
3. Two accounts, two devices (or one account plus a friend):
   - A: **Create Private**, read the code. B: **Join by Code**. Both lists update.
   - Both READY, A presses **START**. Both land in the **same** GAME server.
     The GAME server's console (F9 → Server) shows
     `party arrived from the menu (ticket) — Broker, 2 expected`.
     `(teleport data)` there means the ticket read failed — still works, but
     check MemoryStore.
   - Neither sees "locked by another server" on arrival.
   - Play to a collapse (or use the dev panel, F2 → ENDINGS). ~4 s after the
     card, BACK TO THE LOBBY, and both land together in a MENU server with
     "Run over. The firm is hiring again."
   - **SOLO** from a fresh account reserves its own server and does the same.
4. Quick Match from a third client should find a public lobby.

---

## Why this is needed

BrokeStreet is designed as **two places sharing one codebase**:

| | |
|---|---|
| **MENU** (`75778569375588`, already published) | The office is a locked backdrop. You live in a full-screen GUI: matchmaking, private codes, public lobby browser, shop, leaderboards. You cannot walk. |
| **GAME** (does not exist yet) | You teleport in on a reserved server and actually play. |

Creating the second place requires a Roblox account, so it could not be done
overnight. The code is already written for both.

## What happens in the meantime

`Config.PLACES.GAME` is `0`, which the code reads as *"the second place does not
exist yet."* In that state:

- The menu still opens and every screen works.
- Pressing **START** or **SOLO** does **not** teleport. It closes the menu,
  unfreezes your character and starts the run **in the current server**.
- The whole day loop — trading, news, events, heat, arrest, shop, collapse — is
  fully playable.

What you lose until you do this: cross-server public lobbies, and joining a
friend's private code from a different server.

---

## The steps

1. In Roblox Studio, with **Broke Street** open: **File → Publish to Roblox As…**
2. Choose **Create new place** inside the *same experience* — not a new
   experience. It must be a place under the existing game, or teleporting between
   them will be blocked.
3. Name it something like `BrokeStreet — Floor`.
4. Publish. Studio will show you the new place. Copy its **place ID** — it is the
   number in the URL on the Creator Dashboard, or right-click the place in the
   Asset Manager → **Copy ID to Clipboard**.
5. Open `src/shared/Config.luau`, find:

   ```lua
   Config.PLACES = {
       MENU = 75778569375588,
       GAME = 0,
   }
   ```

   and replace the `0` with the new place ID.

6. In the Creator Dashboard, open the **experience's** settings → **Security** and
   turn on **Enable Studio Access to API Services**. Matchmaking uses
   MemoryStore and saving uses DataStores; without this they silently fall back
   to in-memory stubs and nothing persists between sessions.

7. Publish both places once more so they share the updated code.

That is all. The same START button now reserves a server and teleports the party.
Nothing else changes — there is no second code path to maintain.

---

## Which place is which

`src/shared/PlaceRole.luau` decides at runtime from `game.PlaceId`. You never
set it by hand except in Studio, where `Config.STUDIO_ROLE` forces it:

```lua
Config.STUDIO_ROLE = "GAME"   -- drop straight onto the floor when playtesting
Config.STUDIO_ROLE = "MENU"   -- exercise the front-end instead
```

Studio can never teleport, so a Studio playtest of the MENU role always uses the
local-start fallback. That is expected, and it is the same code path the
unpublished state uses — so testing one tests the other.

---

## Sanity check after switching it on

1. Join the **menu** place. You should be locked in the GUI, unable to walk.
2. **Create Private** → you get a 6-character code.
3. On another device or account, **Join by Code** with that code. The member list
   should update in both clients.
4. **START** → both clients land in the *same* game server and can walk.
5. **Quick Match** from a fresh client should find a listed public lobby.

If step 4 puts you in two different servers, the reservation is not being shared —
check that both places are in the same experience.
