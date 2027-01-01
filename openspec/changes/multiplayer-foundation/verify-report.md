# Verify Report: multiplayer-foundation

Mode: static analysis + orchestrator/user runtime evidence. Static review is not runtime proof.
Verdict: PASS WITH SUGGESTIONS (0 CRITICAL, 0 WARNING, 4 SUGGESTION)

Evidence given (not mine): Godot MCP load of menu + arena = 0 errors/warnings (4.8). User: host+1 and host+2 clients on 127.0.0.1, cats spawn, each client controls own cat, movement syncs (verifies spike 2.4).

## Manual runtime checks (2026-12-24, user, local instances)
All passed: ready timeout (stalled client disconnected after 20 s), host quit in game, client quit in game, late join, port in use, connect timeout, 6-player cap, leave and rejoin from lobby. Spike 1.2 is confirmed: both FULL and STARTED reasons reach the client.

## Manual runtime checks (2027-01-01, user)
- Two-PC test with an exported Windows build (V6): passed. This build still had the defect below.
- Standalone arena, invalid address/port, host starts alone, client cannot start, host quit in lobby, six cats spawned, client quit while loading: all passed (the standalone arena after the fix below).

## Defect found and fixed (2027-01-01)
The camera did not follow the cat. `test_arena.tscn` lacked `node_paths` on `PlayerSpawner`, so `camera_rig` and `spawn_points` were null with no error: no camera follow, and every cat spawned at the origin. The 2026-12-24 report wrongly marked camera follow and spawning as passing. Fixed, confirmed by a headless probe and by the user.

## Compliance matrix (S=STATIC-OK, U=USER-VERIFIED)
network-session
- Host succeeds: S+U
- Port in use: S+U (second host shows "could not host on port 7777")
- Join succeeds: S+U
- Invalid address/port: S+U
- Unreachable/timeout: S+U (timeout error, stays in menu)
- Seventh peer rejected: S+U (7th gets "Session is full")
- Registry tracks peers: S+U (lobby leave and rejoin, clean list)
- Client quits mid-game or while loading: S+U (others continue)
- Host quits lobby/game: S+U
- Join during game (STARTED): S+U (client shows that the game already started)
- Direct connection only: S+U (no relay code; two-machine test)
multiplayer-lobby
- Launch: S+U (load check)
- Join/Leave updates everyone: S+U (6 joined; leave and rejoin from lobby)
- Host starts alone: S+U
- Host starts with clients: S+U
- Client cannot start: S+U (button hidden; server guard and authority-only RPC checked statically)
- Game in progress (no way back): S (no UI in arena)
- Message after host loss: S+U
player-replication
- Cats spawned on start: S+U; Six players: S+U (own spawn point and fur color)
- Input affects only own cat: S+U
- Remote movement/idle: S+U (smoothing; idle visual follows synced velocity)
- Camera follows own cat: S+U (after the fix)
- Client quit removes cat: S+U
- Host quits during game cleanup: S+U (clients disconnected with message)
- Load check: S+U
Standalone arena (G4) run: S+U

## Design / gaps
G1 sorted-index spawn: implemented. G2 start_game server guard: implemented. G3 list rebuilt from registry: implemented. G4 offline self-spawn: implemented (deferred report_level_ready). SceneReplicationConfig format (mode 1=ALWAYS, spawn=false), authority set before enter-tree, spawn_function set before ready report, deferred peer swaps and rejection close: all correct on reading.
Deviations: Leave button (added), deferred level-ready, per-frame Start refresh in _process: all benign.

## Issues
SUGGESTION
1. IPv6 literals rejected by hostname regex (spec says IP/hostname; acceptable for scope).
2. Start refresh polling in _process could be a signal (pending changes); fine for now.
3. No Cancel button while CONNECTING (up to 8 s).
4. README is extra vs. design file table but matches task 5.1; fine.

## Recommendation
Commit the scene fix, then archive.
