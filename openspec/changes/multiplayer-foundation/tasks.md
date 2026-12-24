# Tasks: Multiplayer Foundation

## Review Workload Forecast

| Field | Value |
|-------|-------|
| Estimated changed lines | ~540 (range 450-650, excl. openspec/) |
| 400-line budget risk | High (vs 400); Low vs 800 budget |
| Chained PRs recommended | No |
| Suggested split | Single PR (review_budget_lines=800) |
| Delivery strategy | single-pr-default |
| Chain strategy | none |

Decision needed before apply: No
Chained PRs recommended: No
Chain strategy: pending
400-line budget risk: High

### Suggested Work Units

| Unit | Goal | Likely PR | Focused test command | Runtime harness | Rollback boundary |
|------|------|-----------|----------------------|-----------------|-------------------|
| 1 | Full multiplayer foundation | PR 1 | Godot MCP load check (no runner) | 2-7 local instances, checklist V1-V6 | Revert PR commits |

## Design/spec gaps resolved here
- G1: Design never says how spawn points are chosen; spawn at sorted-peer-id index (task 2.2).
- G2: Lobby "non-host Start ignored" is not explicit; add server guard in `start_game` (1.4).
- G3: Client player list must be seeded and rebuilt from the registry on every signal, not incrementally (3.2).
- G4: Standalone arena run (OfflineMultiplayerPeer) must self-spawn one cat through the barrier (2.3).

## Phase 1: Session core (NetworkManager)
- [x] 1.1 (unloaded, unverified) Create `scripts/net/network_manager.gd`: consts, State, signals, `host()`/`join()` with address/port validation (network-session: host, invalid address).
- [x] 1.2 (written, not loaded; UNVERIFIED SPIKE - needs 2 instances) Early spike: `auth_callback` admission (OK/FULL/STARTED); confirm the rejection reason reaches the client on 4.8 before it closes. If not, stop and report.
- [x] 1.3 (written, not loaded) Registry, pending admissions, CONNECT_TIMEOUT timer, idempotent cleanup, `OfflineMultiplayerPeer` after session, WM_CLOSE_REQUEST (registry, timeout, host-loss).
- [x] 1.4 (written, not loaded) `start_game()` (server-only guard, state to IN_GAME), `_load_game` RPC, `_level_ready` barrier, `all_players_ready`, `take_message()`.
- [x] 1.5 (written, not loaded) `project.godot`: register autoload, set main scene to menu.

## Phase 2: Cat, spawner, arena
- [x] 2.1 (written, not loaded) Edit `scenes/player/cat.tscn` + `scripts/player/cat.gd`: synchronizer (`sync_position`, `sync_yaw`, `velocity`, 0.05 s, spawn=false), owner/remote split, smoothing, 3 m snap.
- [x] 2.2 (written, not loaded) Create `scripts/net/player_spawner.gd`: `spawn_function` in `_ready`, spawn per ready peer at sorted-index SpawnPoint, free cat on disconnect, bind camera.
- [x] 2.3 (written, not loaded) Edit `scripts/camera_rig.gd` (`follow()`) and `scenes/levels/test_arena.tscn` (drop `Cat`, add `Players`, `PlayerSpawner`, 6 SpawnPoints clear of pillars); offline run self-spawns.
- [x] 2.4 (UNVERIFIED SPIKE - needs 2+ instances; no code beyond 2.1-2.3) Early spike: client-owned synchronizers under server-spawned cats start with no node-not-found errors; fix before UI work.

## Phase 3: Menu and lobby
- [x] 3.1 (written, not loaded) Create `scenes/ui/main_menu.tscn`: Menu panel (Host, Join, IP, port, message label) and Lobby panel (list, Start, waiting label).
- [x] 3.2 (written, not loaded) Create `scripts/ui/main_menu.gd`: wire signals, rebuild list from `get_player_ids()` on every event, Start host-only and disabled while admissions pending, show `take_message()`.

## Phase 4: Manual verification (Godot MCP + local instances)
- [ ] V0 Load: menu and arena load, zero errors/warnings (Launch, Load check).
- [ ] V1 Standalone arena: one controllable cat, camera follows.
- [ ] V2 Session, 2 instances: host, join, port in use, bad IP/port, unreachable timeout, solo start (Host*, Join*, Host starts alone).
- [ ] V3 Limits, 7 instances: 6 join, 7th sees "full"; late join sees "started"; client cannot start; no return to lobby (Player cap, Lobby-only joining, Game in progress).
- [ ] V4 Replication, 3 instances: cats per peer, own input/camera only, smooth motion, idle return (One cat, Owner authority, Movement sync, Camera).
- [ ] V5 Disconnects, 3 instances: client quit in lobby/game/loading, host quit in lobby/game, rejoin without restart (Client/Host disconnect, Despawn, Host loss).
- [ ] V6 Two machines over LAN/VPN, firewall prompt (Direct connection only).

## Phase 5: Cleanup
- [ ] 5.1 README with VPN/firewall setup WRITTEN (README.md, new); PENDING: commit `cat_visuals.gd` separately (no commits made by apply).
