# Proposal: Multiplayer Foundation

## Intent

The game is co-op, but the arena holds one static, locally controlled cat. Establish networking before combat and levels are built on single-player assumptions. Success: friends host, join, start, and see each other move.

## Scope

### In Scope
- `NetworkManager` autoload: host, join by IP:port, peer registry, disconnect signals
- Minimal lobby: host/join, player list, host-only Start
- One cat per peer; owner-controlled, synced movement; local-only camera
- Disconnect and connection-failure handling
- Configurable limits: 6 players including host, port 7777

### Out of Scope
- Combat, enemies, levels
- Relay/NAT traversal, dedicated server
- Server authority, anti-cheat
- Join-in-progress, names, colors

## Capabilities

### New Capabilities
- `network-session`: hosting, joining, player cap, failures, disconnects
- `multiplayer-lobby`: player list, host-only start, lobby-only joining
- `player-replication`: per-peer spawn/despawn, authority, movement sync, local camera

### Modified Capabilities
None

## Approach

- ENet listen server; transport isolated in `NetworkManager` for a later relay.
- Server-driven `MultiplayerSpawner` assigns authority from peer id.
- `MultiplayerSynchronizer` replicates owner movement; remote cats interpolate and skip input.
- The session rejects joins after Start.

## Affected Areas

| Area | Impact | Description |
|---|---|---|
| `scripts/net/*` | New | Session, spawning |
| `scenes/ui/*` | New | Menu/lobby |
| `scripts/player/cat.gd`, `scenes/player/cat.tscn` | Modified | Authority, sync |
| `scripts/camera_rig.gd` | Modified | Runtime target |
| `scenes/levels/test_arena.tscn` | Modified | Spawn points replace static cat |
| `project.godot` | Modified | Autoload, main scene |

## Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| NAT/firewall blocks joining | High | Document VPN and firewall setup; show errors |
| Remote jitter | Med | Interpolate; sync alone moves remote cats |
| Manual-only verification | Med | Multi-instance checklist |
| Owner authority allows cheating | Low | Accepted for co-op; revisit before combat |

## Rollback Plan

Revert the change's commits, restoring the static cat, camera target, and main scene. No data migration. Commit the pending `cat_visuals.gd` work separately first so it survives.

## Dependencies

- Same build on every peer; VPN for internet play

## Size Forecast

Roughly 450-650 changed lines, excluding `openspec/`; within the 800-line budget as a single PR. Scene files are the main uncertainty.

## Success Criteria

- [ ] Two or more instances join, start, and see each other move
- [ ] Six players connect; a seventh is rejected
- [ ] Each player controls and follows only their cat
- [ ] Client quit removes its cat everywhere
- [ ] Host quit returns clients to the menu with a message
- [ ] Late or failed joins show an error
- [ ] No script errors on load or during the checklist

## Proposal question round

Assumptions needing user review:
1. Host quit ends the session for everyone?
2. Can the host start alone?
3. Is there no in-game return to lobby in this slice?
4. Is PC the only target?

Assumed answer to all: yes.
