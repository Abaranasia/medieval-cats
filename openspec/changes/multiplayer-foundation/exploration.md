# Exploration: multiplayer-foundation

Engram: `sdd/multiplayer-foundation/explore` (id 873).

## Current state
- `scripts/player/cat.gd`: `CharacterBody3D`, reads `Input.get_vector` in `_physics_process`, no authority check, hardcoded `camera_yaw_degrees = 45`.
- `scripts/player/cat_visuals.gd`: purely visual walk cycle derived from the parent's `velocity`.
- `scripts/camera_rig.gd`: follows a static `target` NodePath.
- `scenes/levels/test_arena.tscn`: static Cat and CameraRig, main scene. No autoloads, no networking, no tests.

## Decisions (confirmed with the user)
| Topic | Decision |
|---|---|
| Connectivity | Direct IP:port over ENet (default port 7777). Players behind home routers use a VPN (Tailscale/ZeroTier). Relay (e.g. Steam) deferred. |
| Movement authority | Owner-authoritative, synced with `MultiplayerSynchronizer`. Revisit before combat. |
| Topology | Listen-server only (one player hosts). Dedicated build deferred; keep transport behind a `NetworkManager` autoload. |
| Lobby | Minimal: host/join, player list, host presses Start. No names or colors. |
| Player cap | 6 (configurable constant). |
| Join in progress | Out of scope. Lobby-only joining. |
| Target platform | PC (assumed, not confirmed). |

## Approach
- `NetworkManager` autoload: `host()`, `join(ip, port)`, signals, player registry.
- `MultiplayerSpawner` with a custom `spawn_function`: server spawns one cat per peer, named by peer id, authority set from spawn data; disconnect despawns.
- `cat.gd` returns early when not the multiplayer authority; the camera rig is bound to the local cat only.
- Remote cats are moved by the synchronizer (unreliable sync + interpolation).
- Testing: multiple local run instances plus a manual checklist (join, move, host quit, client quit). No test runner yet.

## Affected areas
`scripts/player/cat.gd`, `scenes/player/cat.tscn`, `scenes/levels/test_arena.tscn`, `scripts/camera_rig.gd`, `project.godot`, new `scripts/net/*` and `scenes/ui/*`.

## Risks
- Level currently coupled to a single static player.
- Owner authority allows cheating (acceptable for co-op now).
- No NAT traversal without VPN or relay.
- Spawner scene paths must match on all peers; unreliable sync needs interpolation.
- Windows firewall prompt may block hosting.
- Verification is manual only (no test runner).

## Ready for proposal
Yes. Fits a single PR within the 800-line review budget.
