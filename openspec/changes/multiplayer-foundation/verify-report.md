# Verify Report: multiplayer-foundation

Mode: static analysis + orchestrator/user runtime evidence. Static review is not runtime proof.
Verdict: PASS WITH WARNINGS (0 CRITICAL, 4 WARNING, 4 SUGGESTION)

Evidence given (not mine): Godot MCP load of menu + arena = 0 errors/warnings (4.8). User: host+1 and host+2 clients on 127.0.0.1, cats spawn, each client controls own cat, movement syncs (verifies spike 2.4).

## Compliance matrix (S=STATIC-OK, U=USER-VERIFIED, X=UNVERIFIED)
network-session
- Host succeeds: S+U
- Port in use: S / X (run 2 hosts on 7777; Windows ENet socket reuse may let 2nd bind succeed)
- Join succeeds: S+U
- Invalid address/port: S / X (type 999.1.1.1, port 70000)
- Unreachable/timeout: S / X (join dead IP, expect message <=8s, menu usable)
- Seventh peer rejected: S / X (needs 7 instances; spike 1.2)
- Registry tracks peers: S / X (client quit with 3 peers)
- Client quits mid-game: S / X
- Host quits lobby/game: S / X
- Join during game (STARTED): S / X (spike 1.2)
- Direct connection only: S (no relay code) / X two-machine VPN test (V6)
multiplayer-lobby
- Launch: S+U (load check)
- Join/Leave updates everyone: S (list rebuilt from registry) ; join U-partial (2 clients) / leave X
- Host starts alone: S / X
- Host starts with clients: S+U
- Client cannot start: S (button hidden + server guard + authority-only RPC) / X
- Game in progress (no way back): S (no UI in arena)
- Message after host loss: S / X
player-replication
- Cats spawned on start: S+U; Six players: S (6 spawn points, clear of pillars) / X
- Input affects only own cat: S+U
- Remote movement/idle: S+U (smoothing; idle visual follows synced velocity) - idle return not explicitly reported
- Camera follows own cat: S+U
- Client quit removes cat: S / X
- Host quits during game cleanup: S / X
- Load check: U (load only; no full checklist run)
Standalone arena (G4) run: S / X (load verified, not run; OfflineMultiplayerPeer spawn path)

## Design / gaps
G1 sorted-index spawn: implemented. G2 start_game server guard: implemented. G3 list rebuilt from registry: implemented. G4 offline self-spawn: implemented (deferred report_level_ready). SceneReplicationConfig format (mode 1=ALWAYS, spawn=false), authority set before enter-tree, spawn_function set before ready report, deferred peer swaps and rejection close: all correct on reading.
Deviations: Leave button (added), deferred level-ready, per-frame Start refresh in _process: all benign.

## Issues
WARNING
1. Spike 1.2 UNVERIFIED: rejection reason (FULL/STARTED) reaching client is the core of 3 spec scenarios. Test with 7 instances or late join after Start; console prints "[net] rejected by server".
2. Port-in-use unverified; on Windows ENet may allow duplicate UDP bind, which would make "Port in use" scenario fail silently. Test with two instances both hosting 7777.
3. Disconnect paths (client quit, host quit, window close, rejoin without restart, quit while loading) all unexercised at runtime (V5). Editor Stop is not a graceful close; it relies on ENet timeout.
4. tasks.md Phase 4 V1-V6 unchecked; task 5.1 note stale (cat_visuals.gd already committed in b56038f, git shows it clean).
SUGGESTION
1. IPv6 literals rejected by hostname regex (spec says IP/hostname; acceptable for scope).
2. Start refresh polling in _process could be a signal (pending changes); fine for now.
3. No Cancel button while CONNECTING (up to 8 s).
4. README is extra vs. design file table but matches task 5.1; fine.

## Recommendation
Run remaining manual checks (7 instances for cap/late join, quit cases, port in use, bad input, timeout) before archive; none block on code evidence. If spike 1.2 fails, use the fallback documented in network_manager.gd.
