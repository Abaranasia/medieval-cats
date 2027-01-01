# Design: Multiplayer Foundation

## Technical Approach

A `NetworkManager` autoload owns transport, admission, registry, and scene transitions. UI and levels use only its API and signals. The server spawns cats once every peer has loaded the arena; each owner simulates its cat and remote copies interpolate.

## Architecture Decisions

| Topic | Decision | Rejected | Rationale |
|---|---|---|---|
| Rejection reasons | `SceneMultiplayer.auth_callback` handshake; ENet gets `MAX_PLAYERS - 1 + 4` slots so extra peers can be told why | ENet cap, `refuse_new_connections` | Those refuse silently; the spec needs "session full" and "already started". Rejected peers never enter the registry |
| Scene transitions | `NetworkManager` changes to arena and menu | Each scene handles it | One cleanup path, valid in any state |
| Menu and lobby | One scene, two panels | Two scenes | Less code; errors appear in place |
| Spawn timing | Barrier: spawn all when every registered peer reports ready | Spawn on load | Spawn packets fail on peers without the spawner node |
| Interpolation | Sync `sync_*` fields, smooth toward them | Sync `position` directly; snapshot buffer | Direct sync steps at 20 Hz; a buffer is excessive for co-op |
| Camera | Rig stays in the level, unreplicated; target bound at runtime | Camera inside cat | One camera per process; cat stays camera-agnostic |
| After session | Assign `OfflineMultiplayerPeer` | `null` peer | Authority checks stay valid; arena can run standalone |

## Data Flow

    Menu --host/join--> NetworkManager --session_ready--> Lobby panel
    Host Start --RPC _load_game--> all peers load arena
    PlayerSpawner._ready --report_level_ready--> server
    server: all ready --> spawn({peer_id, position}) per peer
    Owner cat --20 Hz--> remote cats

**Admission** (server, on `peer_authenticating`):
1. Pick a code: `STARTED` if in game, `FULL` if registry + pending admissions >= cap, else `OK`.
2. `send_auth(id, [code])`; on `OK`, also `complete_auth(id)` and track the id as pending until connected or failed.
3. The client completes on `OK`. Otherwise it stores the reason and closes itself (deferred, outside the callback). The server does not disconnect it immediately, which could drop the reason; `auth_timeout` removes stragglers.

The client treats `peer_connected(1)` as admission. Start is disabled while admissions are pending, closing the join/start race.

**Disconnects**: on `peer_disconnected`, the server frees that cat (the spawner replicates it) and re-evaluates the ready barrier.

## File Changes

| File | Action | Description | ~Lines |
|---|---|---|---|
| `scripts/net/network_manager.gd` | Create | Session, admission, registry, transitions | 210 |
| `scripts/net/player_spawner.gd` | Create | Spawn/despawn, camera binding | 55 |
| `scripts/ui/main_menu.gd` | Create | Input, messages, player list | 90 |
| `scenes/ui/main_menu.tscn` | Create | Menu and Lobby panels | 90 |
| `scripts/player/cat.gd` | Modify | Owner/remote split | 30 |
| `scenes/player/cat.tscn` | Modify | `MultiplayerSynchronizer` + config | 18 |
| `scripts/camera_rig.gd` | Modify | `follow()` | 6 |
| `scenes/levels/test_arena.tscn` | Modify | Remove `Cat` and rig target; add `Players`, `PlayerSpawner`, 6 `SpawnPoints` markers clear of pillars | 35 |
| `project.godot` | Modify | Autoload, main scene | 5 |

Total ~540. `cat_visuals.gd` is unchanged: it reads `velocity`, which is synced.

## Interfaces / Contracts

```gdscript
# NetworkManager (autoload; no class_name)
const DEFAULT_PORT := 7777
const MAX_PLAYERS := 6            # includes host
const CONNECT_TIMEOUT := 8.0      # covers admission too
enum State { OFFLINE, CONNECTING, LOBBY, IN_GAME }

signal session_ready              # hosting, or admitted as client
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_failed(message: String)
signal session_ended(message: String)
signal all_players_ready          # server only

func host(port := DEFAULT_PORT) -> Error
func join(address: String, port := DEFAULT_PORT) -> Error
func leave(message := "") -> void
func can_start() -> bool
func start_game() -> void         # host only
func report_level_ready() -> void
func get_player_ids() -> Array[int]   # sorted; [1] when offline
func take_message() -> String     # menu reads after a scene change
```

RPCs: `_load_game` (`authority, call_local, reliable`); `_level_ready` (`any_peer, reliable`), which uses the sender id. The host marks itself ready directly.

**PlayerSpawner** (`extends MultiplayerSpawner`): sets `spawn_function` in `_ready` on every peer, before reporting ready. The function sets `name = str(peer_id)`, `position`, and recursive authority before returning the cat. On `Players.child_entered_tree`, a cat owned by this peer is passed to `CameraRig.follow()`, which snaps and then smooths.

**Cat**: caches `is_multiplayer_authority()` in `_ready` and seeds `sync_*` from its transform.
- Owner: existing movement, then writes `sync_position` and `sync_yaw`.
- Remote: no input, gravity, or `move_and_slide`. In `_physics_process`, exponential smoothing (rate 15) with `lerp_angle` for yaw; snaps beyond 3 m.

**Synchronizer**: `sync_position`, `sync_yaw`, `velocity`; `replication_mode = ALWAYS` (unreliable), `replication_interval = 0.05`, `spawn = false` because the initial state comes from spawn data. Continuous sending means a lost final packet cannot leave a cat walking in place.

## Error Handling

| Case | Behavior |
|---|---|
| Invalid address or port | Rejected before connecting. Digits-and-dots input must be a valid IP; otherwise a hostname pattern |
| Port in use | `host()` returns the error; menu shows a message |
| Timeout or unreachable | Timer closes the peer; `connection_failed` |
| Full or started | Specific message; back to menu |
| Host leaves | `server_disconnected` -> cleanup -> menu with "Host disconnected" |
| Window closed | `NOTIFICATION_WM_CLOSE_REQUEST` closes the peer, so others notice promptly |
| Crash or network loss | Detected by ENet's timeout, which is slower |

All paths use one idempotent cleanup: stop timer, close peer, clear registry/pending/ready sets, state `OFFLINE`.

## Testing Strategy

No runner exists; verification is manual.

| Layer | What | Approach |
|---|---|---|
| Load | Scripts and scenes | Godot MCP run; zero errors |
| Standalone | Arena run directly | One controllable cat, camera follows |
| Session | Host, join, solo start, port in use, bad input, unreachable | 2 instances |
| Limits | 6 join, 7th sees "full"; late join sees "started" | 7 instances |
| Replication | Smooth motion, walk animation, own input and camera only | 3 instances, moving and stopping |
| Disconnect | Client and host quit, in lobby and in game; client quits while loading; rejoin without restart | 3 instances |
| Network | LAN or VPN join, firewall prompt | 2 machines |

## Threat Matrix

N/A — no routing, shell, subprocess, VCS/PR automation, executable-file classification, or process-integration boundary.

## Migration / Rollout

No data migration. Revert the change's commits to roll back.

## Open Questions

None blocking. Validate early in apply, on Godot 4.8:
- [ ] The rejection code reaches the client before it closes.
- [ ] Client-owned synchronizers under server-spawned cats start without "node not found" errors.
