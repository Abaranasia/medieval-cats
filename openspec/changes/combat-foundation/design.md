# Design: Combat Foundation

## Technical Approach

The server owns health, damage, enemies and respawn timers; cat movement stays owner-simulated. Rules live in plain classes that GUT tests without a network.

## Architecture Decisions

| Topic | Decision | Rejected | Why |
|---|---|---|---|
| Health replication | Reliable RPC from a server-owned `Health` node; initial value in spawn data | Synchronizer | No late join, so no state to recover |
| Swing | One reliable, `call_local` `Cat._swing(target_ids)` RPC to all, sent on press; only the server resolves hits | Separate visual and hit RPCs | `@rpc("authority")` limits it to the cat's owner |
| Hit check | Loop over living enemies; accept those listed and in range | Loop over received ids | Duplicate ids cannot stack; cats are never targets |
| Arc check | Attacker's client only | Also on server | Owner favors what the attacker sees |
| Cat respawn | RPC on `PlayerSpawner` | RPC on `Cat` | The spawner is server-owned and outlives the cat |
| Enemy respawn | Free, then spawn with a new id | Reset in place | Late hits miss the replacement; stats chosen per spawn |
| Enemy AI | Pure `EnemyBrain` state machine | Logic in `Enemy` | Testable timing |
| Cat/enemy contact | No collision | Shared layer | Delayed copies would jitter the owner |

## Data Flow

    Swing:   owner finds enemies in arc -> _swing RPC -> all: animation; server: validate -> take_damage
    Enemy:   EnemyBrain (server) -> windup ends -> target in reach? -> take_damage
    Damage:  take_damage -> _apply_health RPC -> all: label, flash, died
    Respawn: died (server) -> timer -> _respawn_cat RPC -> all: move cat, restore health

- **Swing validation**: attacker alive, cooldown passed, enemy alive and within range plus tolerance. Measure from `sync_position`; `position` is smoothed on the server.
- **Trust trade-off (accepted)**: `sync_position` is written by the cat's owner, so the range check trusts a client-written position. Acceptable for co-op with invited players.
- **Enemy strike**: locks the nearest living cat when the windup starts; decides the hit only when it ends.

## Interfaces / Contracts

```gdscript
class_name CombatRules # static, pure; distances ignore Y
static func is_in_reach(origin: Vector3, target: Vector3, reach: float) -> bool
static func is_in_arc(origin: Vector3, yaw: float, target: Vector3, reach: float, half_angle: float) -> bool

class_name SwingCooldown extends RefCounted
func try_use(now: float, tolerance: float = 0.0) -> bool
# On success: next = max(now, next) + duration. Absorbs jitter, caps average rate.

class_name Health extends Node
signal changed(current: int, maximum: int)
signal died
func setup(maximum: int) -> void      # spawn function, every peer
func take_damage(amount: int) -> void # server only; the ONLY damage path
func restore() -> void                # called by _respawn_cat
@rpc("authority", "call_local", "reliable") func _apply_health(value: int) -> void

class_name EnemyBrain extends RefCounted
enum State { CHASE, WINDUP, RECOVER }
func tick(delta: float, target_distance: float) -> bool # true = strike lands; INF = no target

# Cat
@rpc("authority", "call_local", "reliable") func _swing(target_ids: PackedInt32Array) -> void

# PlayerSpawner
@rpc("authority", "call_local", "reliable") func _respawn_cat(peer_id: int, position: Vector3) -> void
```

Exported starting values:

| Cat | Value | Enemy | Value |
|---|---|---|---|
| Health / damage | 100 / 25 | Health / damage | 75 / 20 |
| Reach / half angle | 1.8 m / 60° | Speed | 3 m/s |
| Cooldown / tolerance | 0.4 / 0.15 s | Start / strike reach | 1.4 / 1.8 m |
| Range tolerance | 1.5 m | Windup / recovery | 0.5 / 0.8 s |
| Respawn | 5 s | Count / respawn | 3 / 10 s |

## Implementation Constraints

- **Authority**: after the recursive call in `_spawn_cat`, set `Health` back to authority 1.
- **Wiring**: the arena's `EnemySpawner` needs `node_paths=PackedStringArray("spawn_points")`. Elsewhere use `@onready` paths.
- **Server flag**: `Enemy` caches `is_server()` in `_ready()`; after a disconnect the offline peer reports `true`.
- **Layers**: world 1, cats 2, enemies 3. Cats mask 1, 2; enemies mask 1, 3.
- **Lookup**: groups `cats` and `enemies`, skipping dead nodes. Respawn finds cats by peer id and tolerates a missing one.
- **Visuals**: the swing lives in `CatVisuals`, which rewrites arm rotation every frame. `_apply_fur_color` must skip the sword.
- **Enemy sync**: the cats' 20 Hz pattern, plus an on-change windup flag.
- **Initial spawn**: `EnemySpawner` spawns only on `NetworkManager.all_players_ready`.
- **Respawn position**: `_respawn_cat` sets `position` and `sync_position` on every peer, so remotes and the server never keep the death position.
- **Lost target**: a locked windup target that was freed (disconnect) is checked with `is_instance_valid`; no damage, no error.

**Future hooks, not built**: dodge adds a check in `take_damage`; party scaling changes `EnemySpawner._stats_for_spawn()`.

## File Changes

| File | Action | Lines |
|---|---|---|
| `scripts/combat/`: `combat_rules`, `swing_cooldown`, `health`, `health_label` | Create | 115 |
| `scripts/net/remote_smoothing.gd` (extracted from `Cat`) | Create | 20 |
| `scripts/enemy/`: `enemy`, `enemy_brain` | Create | 160 |
| `scenes/enemy/enemy.tscn` | Create | 60 |
| `scripts/net/enemy_spawner.gd` | Create | 70 |
| `scripts/player/`: `cat`, `cat_visuals` | Modify | 95 |
| `scenes/player/cat.tscn` | Modify | 25 |
| `scripts/net/player_spawner.gd` | Modify | 30 |
| `scenes/levels/test_arena.tscn` | Modify | 22 |
| `project.godot` (`attack`: left mouse) | Modify | 20 |
| `test/unit/` | Create/Modify | 370 |

**About 990 lines (620 code, 370 tests; range 850-1100), over the 800 budget.** Recommended split:

| PR | Delivers | Lines |
|---|---|---|
| 1. Kill a chaser | Rules, swing, enemies that chase, die and respawn | ~690 |
| 2. Chasers fight back | Enemy attack; cat health, death and respawn | ~300 |

## Testing Strategy

| Layer | What | How |
|---|---|---|
| Unit, pure | Arc edges, cooldown jitter and rate cap, no strike before windup ends | Plain objects |
| Unit, offline tree | Health clamps, dies once; far, early or dead swings rejected; cats unharmed | Offline peer acts as server |
| Unit, wiring | Peer 7's cat belongs to 7, its `Health` to 1; arena references resolve; respawning a missing cat is harmless | Mostly outside the tree |
| Manual, 3 instances | Matching health, kills by host and client, disconnect while dead | Verify checklist |
| Manual, 2 machines | Hit feel | LAN or VPN |

## Threat Matrix

N/A: no routing, shell, subprocess, VCS/PR automation, executable-file classification, or process-integration boundary.

## Migration / Rollout

No migration required. Revert PR 2 alone, or both.

## Open Questions

- [x] Delivery decided: three PRs (1a, 1b, 2), stacked to `main`.
- [ ] Is a 5 s cat respawn right? Adjustable; not blocking.
