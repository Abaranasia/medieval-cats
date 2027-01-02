# Design: Procedural Labyrinth

## Technical Approach

The host sends one integer seed. Every peer turns it into the same tile grid (`MapLayout`), which drives geometry, spawn markers and enemy routes. Map logic is pure `RefCounted` code; `Labyrinth`, the level root, connects it to the scene.

## Architecture Decisions

| Topic | Decision | Rejected | Why |
|---|---|---|---|
| Grid | 25x25 tiles of 2 m: 8x8 maze cells of 2x2 tiles, 1-tile walls | Thin edge walls | One grid serves every consumer |
| Determinism | Own `RandomNumberGenerator`, `randi_range` only, own shuffle | `randi`, `shuffle`, `pick_random` | Global state differs per peer |
| Build time | `Labyrinth._enter_tree()` | Builder `_ready()` above the spawners | Every `_enter_tree` runs before any `_ready`, so sibling order is irrelevant |
| Seed delivery | `_load_game(seed)` stores it before the scene change | Separate RPC; sending tiles | Nothing can arrive out of order |
| Routes | `AStarGrid2D`, no corner cutting, queried each tick | Navigation mesh; flow field | Synchronous and testable |
| Last stretch | Straight to the cat once it is at most one tile step away | Line-of-sight checks | The tiles involved form an open rectangle |
| Walls | One body, one box per merged rectangle, 1.5 m high | Box per tile; GridMap | Fewer seams and nodes |

## Generation

Order is part of the contract, because each step consumes the same RNG:

1. Recursive backtracker (iterative) connects all 64 cells.
2. Carve the 2x2-cell start room in a random corner, then 2 more rooms that do not overlap. Each is 10x10 m.
3. Open one wall in half of the remaining dead ends, then random closed walls until there are at least 3 loops.
4. Place cats: 6 fixed tiles in the start room, 4 m apart.
5. Place enemies: 3 random tiles, 6 steps apart, each at least half of `D` from the start room's center (`D`: walking distance to the farthest floor tile).

**Always solvable**: carving never disconnects floor. Each wall opened outside a room adds exactly one loop. For step 5, `D` is at least 38 (the opposite corner cell). If the random picks run out of candidates, use the tiles at `D`, `D-6` and `D-12` steps on one shortest path to a farthest tile: all are past `D/2` and 6 steps apart.

## Data Flow

    Host start_game: randi() -> _load_game.rpc(seed) -> every peer: map_seed, change scene
    Labyrinth._enter_tree: seed -> MapGenerator -> MapLayout -> MapBuilder: walls, markers
                                                            -> MapNavigator (server) -> EnemySpawner
    PlayerSpawner._ready -> report_level_ready -> barrier -> spawns (unchanged)
    Enemy._simulate: nearest cat -> next_waypoint() -> move_and_slide

Outside a game, the level uses its exported `standalone_seed`. It prints seed and tile checksum, so two windows can be compared.

## Interfaces / Contracts

```gdscript
class_name MapLayout extends RefCounted   # read-only after generation
const TILE_SIZE := 2.0
var size: Vector2i
var tiles: PackedByteArray                # row-major, 1 = floor
var rooms: Array[Rect2i]                  # tile rects; rooms[0] is the start room
var cat_spawns: Array[Vector2i]           # PR 2
var enemy_spawns: Array[Vector2i]         # PR 2
func is_walkable(tile: Vector2i) -> bool  # false out of bounds
func walkable_cells() -> Array[Vector2i]  # row-major, same order on every peer
func cell_to_world(tile: Vector2i) -> Vector3   # tile center, y = 0
func world_to_cell(point: Vector3) -> Vector2i
func distances_from(tile: Vector2i) -> PackedInt32Array # 4-way steps, -1 unreachable; PR 2

# MapGenerator
static func generate(map_seed: int) -> MapLayout
# MapBuilder
static func wall_rects(layout: MapLayout) -> Array[Rect2i]
static func build(layout: MapLayout, geometry: Node3D, cats: Node3D, enemies: Node3D) -> void
# MapNavigator
func _init(layout: MapLayout) -> void
func next_waypoint(from: Vector3, to: Vector3) -> Vector3
# Labyrinth
@export var standalone_seed: int = 1
var layout: MapLayout
# EnemySpawner, Enemy
var navigator: MapNavigator               # null: straight chase, as today
# NetworkManager
var map_seed: int = 0                     # cleared by _reset_session()
func _load_game(new_seed: int) -> void    # RPC mode unchanged
func _change_to_level() -> void           # seam: tests override it
```

- **`next_waypoint`**: a path of at most 2 tiles returns `to`; otherwise the center of the second tile. It clamps points to the grid, allows partial paths, and returns `to` if no path exists.
- **Enemy**: only chase movement and the yaw while moving use the waypoint. Targeting, stopping and attacks keep straight-line distance: 2 m walls keep bodies 2.65 m apart, beyond the 1.8 m strike.
- **Corners**: turning at a tile edge toward the next center leaves about 0.45 m to the corner; the enemy radius is 0.35 m.
- **Scene**: both spawners need `node_paths` in `labyrinth.tscn`.

**Later generators and pickups** read `Labyrinth.layout`. The server picks from `walkable_cells()`, skips `cat_spawns` and `enemy_spawns`, filters by `distances_from()`, converts with `cell_to_world()` and spawns through a `MultiplayerSpawner`. They must use their own RNG, or existing seeds would change maps.

## File Changes

| File | Action | PR |
|---|---|---|
| `scripts/map/map_layout.gd`, `map_generator.gd` | Create; spawns added in PR 2 | 1, 2 |
| `scripts/map/map_builder.gd`, `labyrinth.gd` | Create | 2 |
| `scenes/levels/labyrinth.tscn` | Create: arena environment, camera, countdown and spawners, no walls or markers | 2 |
| `scripts/map/map_navigator.gd` | Create | 3 |
| `scripts/map/labyrinth.gd` | Modify: session seed, navigator | 3 |
| `scripts/enemy/enemy.gd`, `scripts/net/enemy_spawner.gd` | Modify: navigator | 3 |
| `scripts/net/network_manager.gd` | Modify: seed; `ARENA_SCENE` becomes `LEVEL_SCENE` | 3 |
| `test/unit/test_map_*.gd`, `test_labyrinth.gd`, `test_game_start.gd` | Create | 1-3 |
| `test/unit/test_enemy.gd`, `test_enemy_spawner.gd`, `test_network_manager.gd` | Modify | 3 |

## Testing Strategy

Each row starts as a failing assertion, not a parse error: add an empty stub first. Generator tests loop over 200 seeds.

| PR | Behavior | Test |
|---|---|---|
| 1 | Determinism | Same seed, same tiles, even with global `randi()` calls in between; seeds 1-20 are not all equal; golden checksum for one seed |
| 1 | Shape | Flood fill reaches all floor; solid border; every floor tile in an open 2x2 block; rooms open |
| 1 | Loops | Wall groups (8-way) not touching the border: at least 3. Independent of the generator's count |
| 1 | Coordinates | Tile to world and back; out of bounds is not walkable |
| 2 | Spawns | 6 distinct tiles in the start room; 3 walkable tiles meeting both distances; same seed, same spawns |
| 2 | Geometry | Wall rectangles cover each wall tile once and no floor; shapes match them; a body moved into a wall stops |
| 2 | Ordering | Level in the tree: markers exist, no `push_error`, one cat in the start room, 3 enemies |
| 3 | Navigator | U-shaped wall: each step is walkable and ends at the cat, also after the cat moves; no corner cutting; outside points are safe |
| 3 | Enemy | Reaches a cat behind a real U-shaped wall; without a navigator it stays stuck (control) |
| 3 | Injection | First and replacement enemies get the navigator |
| 3 | Seed | Two `NetworkManager` copies on loopback (pattern of `test_client_authority.gd`): same seed on both, level changed once; reset clears it; the level uses it |

The golden value is recorded once the other PR 1 tests pass; it flags an engine update that changes the RNG.

**Manual**: two windows show one checksum and a new game shows another; cats visible beside walls; enemies do not snag on corners or wall seams.

## Threat Matrix

N/A: no routing, shell, subprocess, VCS/PR automation, executable-file classification, or process-integration boundary.

## Migration / Rollout

Stacked PRs after #8 and #9, each passing on its own. Limits are estimates of additions plus deletions; recount with `git diff --numstat` before each PR.

| PR | Code and tests | Planning docs | Total |
|---|---|---|---|
| 1. Map data | 320 | 400: proposal, design, tasks, `labyrinth` spec | 720 |
| 2. Level, run directly | 500 | 15: task ticks | 515 |
| 3. Integration, default level | 420 | 80: `enemy` and `network-session` deltas, ticks | 500 |

If PR 1 passes 760, move room carving to PR 2. Reverting PR 3 restores the arena. All players need the same build. No data migration.

## Open Questions

None blocking. Assumed while the owner is away:

- 2 extra rooms, 3 loops minimum and the half-of-`D` enemy distance (at least 38 m) are starting values to tune by playing.
- Enemies visibly move in 8 directions between tiles.
- Route cost for 3 enemies is unmeasured; check it in PR 3 and cache by tile pair if needed.
- A modified client can still hit through walls, as the proposal accepts.
- Unverified: a test subclass of `NetworkManager` inherits its RPC settings. If not, replace the override with a `Callable`.
