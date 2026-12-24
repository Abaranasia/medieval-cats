# Verify Report: multiplayer-foundation

Mode: static analysis + orchestrator/user runtime evidence. Static review is not runtime proof.
Verdict: PASS WITH WARNINGS (0 CRITICAL, 2 WARNING, 4 SUGGESTION)

Evidence given (not mine): Godot MCP load of menu + arena = 0 errors/warnings (4.8). User: host+1 and host+2 clients on 127.0.0.1, cats spawn, each client controls own cat, movement syncs (verifies spike 2.4).

## Manual runtime checks (2026-12-24, user, local instances)
All passed: ready timeout (stalled client disconnected after 20 s), host quit in game, client quit in game, late join, port in use, connect timeout, 6-player cap, leave and rejoin from lobby. Spike 1.2 is confirmed: both FULL and STARTED reasons reach the client.
Deferred: two-machine VPN test (V6), to be run at a later stage.

## Compliance matrix (S=STATIC-OK, U=USER-VERIFIED, X=UNVERIFIED)
network-session
- Host succeeds: S+U
- Port in use: S+U (second host shows "could not host on port 7777")
- Join succeeds: S+U
- Invalid address/port: S / X (type 999.1.1.1, port 70000)
- Unreachable/timeout: S+U (timeout error, stays in menu)
- Seventh peer rejected: S+U (7th gets "Session is full")
- Registry tracks peers: S+U (lobby leave and rejoin, clean list)
- Client quits mid-game: S+U (its cat disappears, others continue)
- Host quits lobby/game: S+U in game (2 clients get "host disconnected") / X in lobby
- Join during game (STARTED): S+U (client shows that the game already started)
- Direct connection only: S (no relay code) / X two-machine VPN test (V6)
multiplayer-lobby
- Launch: S+U (load check)
- Join/Leave updates everyone: S+U (6 joined; leave and rejoin from lobby)
- Host starts alone: S / X
- Host starts with clients: S+U
- Client cannot start: S (button hidden + server guard + authority-only RPC) / X
- Game in progress (no way back): S (no UI in arena)
- Message after host loss: S+U
player-replication
- Cats spawned on start: S+U; Six players: S (6 spawn points, clear of pillars) / X
- Input affects only own cat: S+U
- Remote movement/idle: S+U (smoothing; idle visual follows synced velocity) - idle return not explicitly reported
- Camera follows own cat: S+U
- Client quit removes cat: S+U
- Host quits during game cleanup: S+U (clients disconnected with message)
- Load check: U (load only; no full checklist run)
Standalone arena (G4) run: S / X (load verified, not run; OfflineMultiplayerPeer spawn path)

## Design / gaps
G1 sorted-index spawn: implemented. G2 start_game server guard: implemented. G3 list rebuilt from registry: implemented. G4 offline self-spawn: implemented (deferred report_level_ready). SceneReplicationConfig format (mode 1=ALWAYS, spawn=false), authority set before enter-tree, spawn_function set before ready report, deferred peer swaps and rejection close: all correct on reading.
Deviations: Leave button (added), deferred level-ready, per-frame Start refresh in _process: all benign.

## Issues
WARNING
1. Disconnect paths still unexercised: host quit in lobby, client quit while loading (V5).
2. tasks.md Phase 4 V0-V6 unchecked; task 5.1 note stale (cat_visuals.gd already committed in b56038f).
SUGGESTION
1. IPv6 literals rejected by hostname regex (spec says IP/hostname; acceptable for scope).
2. Start refresh polling in _process could be a signal (pending changes); fine for now.
3. No Cancel button while CONNECTING (up to 8 s).
4. README is extra vs. design file table but matches task 5.1; fine.

## Recommendation
Before archive, run the two-machine VPN test (V6) and the remaining local checks: invalid address/port, standalone arena, host starts alone, client cannot start, six cats spawned, host quit in lobby, client quit while loading.
