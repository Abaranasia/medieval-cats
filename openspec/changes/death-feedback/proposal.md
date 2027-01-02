# Proposal: Death Feedback and Respawn Fix

## Intent

Dead cats stay upright and nothing says when they return. Also, stale owner packets can briefly pull a respawned cat back to its death position. Make death and return clear, and respawn position reliable.

## Scope

### In Scope
- Dead cat lies on its side for every peer until respawn
- Corpse blocks nobody
- Centered "Respawning in N" countdown, dead player only
- Life number sent with the position; positions from another life ignored
- Mark `combat-foundation` check 2.7 passed

### Out of Scope
- Labyrinth, enemy generators, healing pickups
- Death animation, spawn invulnerability, ally revive, host-synced countdown

## Capabilities

### New Capabilities
None

### Modified Capabilities
- `combat`: corpse, countdown and respawn. Its base spec is still in `changes/combat-foundation/specs/`; archive that change first.
- `player-replication`: movement sync ignores positions from another life.

## Approach

Peers derive pose, collision and countdown from replicated `Health`; no new death RPC. The countdown uses the local `respawn_delay`. The server stays authoritative for respawn.

### Exploration notes
- `Health.changed` fires on death and `restore()`; `died` fires on death only.
- `_process` in `cat_visuals.gd` overwrites `Visual.position.y`, limb and tail rotation each frame; a tilt needs a ground offset.
- Enemies already ignore the cat layer; only cat-cat collision changes.
- `sync_position` is sent continuously, even while dead. Packets may also arrive before the respawn RPC, so prefer an exact life match.
- Life and position must apply together; separate properties depend on order.
- `_on_player_entered` identifies the local cat before it is ready.
- Attack uses `_unhandled_input`; countdown Controls must ignore the mouse.
- `test_client_authority.gd` has a loopback host/client for the stale-packet test.

## Affected Areas

| Area | Impact | Description |
|---|---|---|
| `scripts/player/cat.gd`, `cat_visuals.gd` | Modified | Corpse, life check |
| `scenes/player/cat.tscn` | Modified | Replicated life |
| `scripts/net/player_spawner.gd` | Modified | Life in respawn, countdown hook |
| `scenes/levels/test_arena.tscn` | Modified | Countdown instance |
| `scripts/ui/`, `scenes/ui/` | New | Countdown |
| `test/unit/` | New/Modified | Tests first |

## Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| Life mismatch freezes a remote cat | Med | Test repeated deaths over loopback |
| Countdown drifts from host | Low | Hold at 1; respawn hides it |
| Corpse clips the floor | Low | Three-window check |

## Rollback Plan

Revert the PR. No saved data; all peers must run the same build.

## Dependencies

- PR #7 (merged)

## Success Criteria

- [ ] Every window shows the corpse, then the cat standing at its spawn
- [ ] Only the dead player sees 5 to 1
- [ ] Cats walk through corpses; living cats still collide
- [ ] A stale position delivered after respawn changes nothing
- [ ] `bash tools/run_tests.sh` passes

## Assumptions (owner away)

- The health label stays at 0 above the corpse.
- The camera stays on the corpse.
- One PR within 800 lines; stack only if the forecast exceeds it.
