# Rojo live-sync — BrokeStreet

**Port `34890`** (not Rojo's default 34872, so it will not collide with another
game's serve session).

## Start the live server
```
rojo serve
```
It reads `servePort` from `default.project.json`, so no `--port` flag is needed.

## Connect from Studio
1. Open the **Broke Street** place (placeId `75778569375588`).
2. Plugins tab → **Rojo** → **Connect**.
3. If the address box is showing the default, set port to **34890**.

## What Rojo owns vs what Studio owns

| Owned by Rojo (`src/`) | Owned by the place file (Studio) |
|---|---|
| `ReplicatedStorage.Shared` | `Workspace.BrokeStreet_Map` (all geometry) |
| `ServerScriptService.Server` | Lighting settings |
| `StarterPlayer.StarterPlayerScripts.Client` | Meshes / generated assets |

**Rule:** all *code* lives in `src/` and syncs in. All *geometry* lives in the place
and is built through the Studio MCP. Never hand-edit code in Studio — Rojo will
overwrite it on the next sync.
