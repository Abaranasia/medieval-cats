# Design: Death Feedback and Respawn Fix

## Technical Approach

The server numbers each cat's lives and sends the number in the respawn RPC. The owner sends life and position as one value; receivers drop positions from another life. Corpse and countdown derive from `Health.changed`.

## Architecture Decisions

| Topic | Decision | Rejected | Why |
|---|---|---|---|
| Wire format | One `Vector4`: xyz position, w life | Separate property; `Array` | Depends on property order; needs shape checks |
| Accept rule | Exact match | `>=` | A newer position would slide the corpse to spawn |
| Life source | Absolute number from the server | Peers increment | Cannot drift |
| Yaw, velocity | Unguarded | Pack them too | Cosmetic on remotes; next packet corrects them |
| Corpse collision | `collision_layer = 0`, then the scene's value | Disable the shape | Bodies scan by mask, so this is enough |
| Pose | Snap `Visual` -90° around Z | Rotate the body | Body yaw is synced |
| Countdown | Arena `CanvasLayer` bound by `PlayerSpawner` | Child of `Cat` | The spawner already identifies the local cat |

## Data Flow

    Move:    owner getter -> Vector4 -> remote setter: same life? -> sync_position
    Death:   _apply_health(0) -> changed -> all: corpse; local cat: countdown
    Respawn: server timer -> _respawn_cat(peer, position, life + 1) -> all: respawn_at()

Arrival order, for a receiver at life n:

| Case | Result |
|---|---|
| Life n packet before the respawn RPC | Accepted; corpse settles where the owner died |
| Life n packet after the RPC | Ignored; cat stays at spawn |
| Life n+1 packet before the RPC | Ignored; the RPC then places the cat |
| Lost packet | The next one replaces it |

**Why no cat can freeze**: the reliable RPC assigns the same life on every peer, owner included. The property is sent every 0.05 s even when unchanged (`ALWAYS`), so positions are accepted again once both sides have the RPC. Never switch it to `ON_CHANGE`.

## Interfaces / Contracts

```gdscript
# Cat
var life: int = 0                 # changed only by respawn_at()
var sync_position: Vector3        # last accepted; no longer replicated directly
var sync_life_position: Vector4:  # replicated, no storage
	get:
		return Vector4(sync_position.x, sync_position.y, sync_position.z, life)
	set(value):
		if value.w == float(life):
			sync_position = Vector3(value.x, value.y, value.z)
func respawn_at(new_position: Vector3, new_life: int) -> void

# CatVisuals
func set_down(down: bool) -> void # _process returns early while down

# PlayerSpawner
@export var countdown: RespawnCountdown
func _respawn_cat(peer_id: int, position: Vector3, life: int) -> void # RPC mode unchanged

# RespawnCountdown extends CanvasLayer
func track(health: Health, delay: float) -> void
static func seconds_shown(seconds_left: float) -> int # maxi(1, ceili(seconds_left))
```

- `respawn_at()` sets life, both positions and zero velocity, then calls `health.restore()`. No `await`, so the getter never mixes lives.
- `_respawn` reads `life` when the timer fires.
- `_on_health_changed` updates the corpse before its full-health early return.
- Down offset `(-0.7, 0.34, 0)` centers the body and rests its lower arm on the floor. `set_down` cancels swings; standing clears the offset.
- Countdown is a centered label reading "Respawning in N"; its Controls use `MOUSE_FILTER_IGNORE`.
- `track`'s death handler resets the remaining time to `delay` on every death.
- A missing `countdown` calls `push_error`, like `camera_rig`; test helpers must set one.

## File Changes

| File | Action | Description |
|---|---|---|
| `scripts/player/cat.gd`, `cat_visuals.gd` | Modify | Life filter, corpse |
| `scenes/player/cat.tscn` | Modify | Replicate `sync_life_position` instead of `sync_position` |
| `scripts/net/player_spawner.gd` | Modify | Life in RPC, countdown |
| `scripts/ui/respawn_countdown.gd`, `scenes/ui/respawn_countdown.tscn` | Create | Countdown |
| `scenes/levels/test_arena.tscn` | Modify | Instance, `node_paths` |
| `test/unit/test_respawn_countdown.gd` | Create | Countdown |
| `test/unit/test_{cat_health,cat_swing,player_spawner,client_authority}.gd` | Modify | Tests below |
| `openspec/changes/combat-foundation/tasks.md` | Modify | Mark 2.7 |

## Testing Strategy

Loopback tests extend `test_client_authority.gd`. Calling `_respawn_cat` on one branch without `.rpc` fixes the arrival order; a long `respawn_delay` keeps the real timer out.

**Stale position after respawn** (loopback, client-owned cat, host smoothing enabled):

1. Put the client cat at (9, 0, 9); wait until the host has it.
2. Kill it, then respawn it on the host only.
3. Set client `velocity` to a marker and wait for it on the host. This proves a life 0 packet arrived after respawn.
4. Host `position` and `sync_position` are still at spawn.
5. Respawn on the client and move it; the host follows.

| Behavior | Layer | Test |
|---|---|---|
| Life filter | Unit | At life 1, lives 0 and 2 change nothing; 1 applies |
| Early position | Loopback | Respawn on the client only: host corpse stays. Then on the host: it follows |
| No freeze | Loopback | Three timer respawns, client-owned and host-owned cat; the remote follows each time |
| Wiring | Unit | Three replicated properties, all `ALWAYS`; arena countdown resolves |
| Pose | Unit, loopback | Dead: tilted, no mesh below the floor. Restored: upright. Client copy matches |
| Collision | Unit | `test_move`: blocked alive, free dead, blocked after restore |
| Countdown | Unit | Centered "Respawning in N": 5.0 shows 5, 4.0 shows 4, -3 shows 1; hidden after restore; die, restore, die restarts at the full delay; ignores mouse |
| Dead player only | Loopback | Client dies: its countdown shows, the host's does not |
| Look | Manual, 3 windows | Corpse, countdown, respawn |

**RED order**: add `life` and the RPC argument without the filter first. The stale test must fail because the host returns to (9, 0, 9), not on a parse error.

## Threat Matrix

N/A: no routing, shell, subprocess, VCS/PR automation, executable-file classification, or process-integration boundary.

## Migration / Rollout

No data migration; all peers need the same build. Archive `combat-foundation` first.

## Open Questions

None blocking. Assumed while the owner is away: the pose snaps with limbs as they were at death, a corpse may turn briefly if new yaw arrives before the RPC, and it may clip a nearby wall.
