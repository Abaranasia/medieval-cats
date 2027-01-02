# Design: Healing Pickups

## Technical Approach

`MapGenerator` picks 4 healing sites from the seed, and every peer builds the same pickups there. The server alone collects, heals through a new `Health.heal()`, and replicates whether each pickup is available.

## Architecture Decisions

| Topic | Decision | Rejected | Why |
|---|---|---|---|
| Site picking | Extract the random loop of `_pick_far_tiles` as `_pick_spaced(candidates)`; healing passes its own candidates | Exclusions in `_pick_far_tiles` | Its path fallback ignores exclusions; healing needs no fallback (proof below) |
| RNG | Own RNG, `map_seed ^ HEALING_SALT`, after the generator sites | Continue another RNG | Existing maps and sites cannot move |
| Creation | Each peer builds `Pickups/Pickup0..3` in `Labyrinth._enter_tree()` | `MultiplayerSpawner` | Same as generators: equal paths are enough for RPCs |
| Detection | Server checks distance to `sync_position` every physics tick | `Area3D` signals | A cat hurt while standing on a pickup must heal; no physics layers needed |
| Two cats | Nearest hurt cat wins; ties go to tree order | First in the group | Otherwise the same player would win every shared wait |
| Return delay | Countdown in the same server tick | `SceneTreeTimer` | Tests can step 20 s without waiting |
| State | Reliable RPC `_set_available(bool)` | Synchronizer | Changes rarely; no late join |
| Flash | `Cat` stores its health in `_ready()` and after every change, and flashes only on a drop | Extra argument on `Health.changed` | Leaves the signal's other listeners alone |

## Placement Guarantees

Candidates are all walkable tiles except the start room and the generator sites. Sites are at least 8 walking steps apart. Every rule holds by construction, so only the count needs proof: **random picks never run out, on any seed.**

1. **Floor outside the start room is at least 360 tiles.** The other 60 cells give 240. The maze is a tree with 63 openings, at most 3 of them between the start room's 4 cells. The other 60 or more add 2 tiles each: 120. Rooms and loops only add floor.
2. **At least 356 candidates** remain after removing 4 generator sites.
3. **One pick removes at most 113**: tiles within 7 walking steps lie inside a diamond of `2*7*7 + 2*7 + 1` tiles.
4. Before the fourth pick, at least `356 - 3 * 113 = 17` candidates remain, whatever was drawn before.

- **Limit**: this proves up to 4 pickups at spacing 8. More pickups or wider spacing need a new proof, so the count is a constant, like `GENERATORS`; the other tuning values are exported.
- **Reachable**: the floor stays connected without the generator tiles (proven in `enemy-generators`), and no pickup is on one.

## Data Flow

    seed -> MapGenerator -> healing_sites -> Labyrinth: Pickups/Pickup0..3 on every peer
    server tick -> available? -> nearest hurt cat within radius
        -> _set_available.rpc(false): every peer hides it
        -> Health.heal(40) -> _apply_health.rpc -> label on every peer, no flash
    server tick -> 20 s counted down -> _set_available.rpc(true) -> can heal in that same tick

## Interfaces / Contracts

```gdscript
# MapLayout
var healing_sites: Array[Vector2i]
# MapGenerator
const HEALING_SITES := 4
const HEALING_SPACING := 8
const HEALING_SALT := 0x6865616C
static func _pick_spaced(layout: MapLayout, rng: RandomNumberGenerator,
		candidates: Array[Vector2i], count: int, spacing: int) -> Array[Vector2i]

# Health
func is_hurt() -> bool              # alive and below maximum
func heal(amount: int) -> void      # server only; needs amount > 0 and is_hurt(); capped

class_name HealingPickup extends Node3D
@export var heal_amount: int = 40
@export var return_delay: float = 20.0
@export var radius: float = 1.0     # meters, on the ground plane
var available: bool = true
@rpc("authority", "call_local", "reliable")
func _set_available(value: bool) -> void   # also sets `visible`
```

- **Golden values**: `_pick_spaced` must keep the order of RNG draws; the generator-site checksum checks it.
- **Server only**: `_ready()` calls `set_physics_process(multiplayer.is_server())`. Asking later is unsafe: a disconnected client looks like a server.
- **Skipped cats**: those queued for deletion, as in `Enemy`.
- **Radius**: 1 m stays inside the pickup's own 2 m tile, so it cannot reach through walls.
- **RPC timing**: nothing is sent before cats spawn, which is after every peer has loaded the level.
- **Look**: a green emissive sphere with its lowest point above `MapBuilder.WALL_HEIGHT`, and a flat floor disc marking where to step. No collision.

## File Changes

| File | Action |
|---|---|
| `scripts/map/map_generator.gd`, `scripts/map/map_layout.gd` | Modify: healing sites |
| `scripts/map/labyrinth.gd`, `scenes/levels/labyrinth.tscn` | Modify: `Pickups` node, `_build_pickups()` |
| `scripts/combat/health.gd`, `scripts/player/cat.gd` | Modify: `heal()`, `is_hurt()`; flash only on a drop |
| `scripts/pickups/healing_pickup.gd`, `scenes/pickups/healing_pickup.tscn` | Create |
| `test/unit/test_healing_pickup.gd` | Create |
| `test/unit/test_{map_generator,labyrinth,health,cat_health,client_authority}.gd` | Modify |

## Testing Strategy

Strict TDD with `bash tools/run_tests.sh`: stub, failing assertion, implementation, refactor. Order: placement, `Health`, flash, pickup, level, network.

| Area | Test |
|---|---|
| Placement | 200 seeds: 4 walkable sites, 8 steps apart, outside the start room, off generators; same seed repeats them despite global `randi()` |
| Proof | 200 seeds: at least 356 candidates, counted in the test without generator helpers |
| Golden | Existing maze and generator-site checksums pass unedited |
| `Health` | 30 to 70; 80 to 100; dead, full and non-positive amounts emit nothing |
| Flash | Partial heal updates the label without a flash; the next damage flashes |
| Pickup | Heals once; unused by full, dead or distant cats; heals a cat hurt while standing; nearest of two; waits the full delay, then heals a waiting cat |
| Level | Pickups match the sites and still work after victory; the arena has none; glow above the walls |
| Loopback | Both peers agree on health and visibility through use and return; a client can neither heal nor call `_set_available` on the host |

**Loopback setup**: both branches share the `cats` group, so keep both copies of the cat at the same position; the host's wins the tie. Move both away before the pickup returns, or the cat uses it again.

**Manual**: two windows agree; the glow shows behind walls; 40 health and 20 s feel right.

## Threat Matrix

N/A: no routing, shell, subprocess, VCS/PR automation, executable-file classification, or process-integration boundary.

## Size and Rollout

One PR, estimated additions plus deletions against the objective PR's branch:

| Planning docs | Production | Tests | Total |
|---|---|---|---|
| 310 | 160 | 250 | **720 of 800** |

Margin is thin. Recount with `git diff --numstat` after the pickup tests; if the forecast passes 780, move placement and the planning docs to a first PR. Leave out the unrelated `addons/gut/**/*.import` changes. All players need the same build; no data migration. Rollback: revert the PR.

## Open Questions

None blocking. Assumed while the owner is away: 1 m radius, spacing 8, and nearest cat wins.
