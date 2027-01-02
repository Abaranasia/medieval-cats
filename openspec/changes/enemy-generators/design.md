# Design: Enemy Generators

## Technical Approach

Every peer already builds the same `MapLayout` from the seed. It gains 4 generator sites, and `Labyrinth` places a generator on each. Generators reuse `Health`, so damage needs no new RPC. Production and victory follow from generator health.

## Architecture Decisions

| Topic | Decision | Rejected | Why |
|---|---|---|---|
| Site picking | Generalize the enemy spawn picker and its fallback (count, spacing, distance divisor) | Second picker | One algorithm to prove |
| RNG | Own generator, seeded `map_seed ^ GENERATOR_SALT` | Continue the maze RNG | Removing enemy spawns in PR 3 must not move sites |
| Creation | Each peer builds `Generators/Generator0..3` in `Labyrinth._enter_tree()` | `MultiplayerSpawner` | No late join; equal paths are enough for `Health` RPCs |
| Hit ids | Generators use `-1 - index`; enemy ids are 0 or more | Second RPC argument; shared counter | No collision, and `_swing` keeps its signature |
| Hit loops | One helper returns both groups as an array | Dictionary by id | Loopback tests hold two enemies with the same id in one tree; a dictionary would drop one |
| Production | The `Generators` node becomes the spawner's `spawn_points` | New production class | Slots, delay and positions already work; only a "generator alive" check is missing |
| Victory | Each peer derives it from replicated health | Victory RPC | No second state to keep in sync |
| Destroyed generator | Node stays, without collision, glow or label | Free it | Keeps paths and slot indices valid |

## Placement Guarantees

`D` is the walking distance, in 2 m tile steps, from the start room's center to the farthest floor tile. Each site `s` has `3 * distance(s) >= D`, and sites are at least 8 steps apart (walking, not straight-line).

These hold on every seed:

- **`D >= 40`**: the opposite corner tile is 20 columns and 20 rows away.
- **Outside the start room**: sites are at least 14 steps from its center; its own tiles are at most 4.
- **Fallback**: if random picks run out, use the tiles at `D`, `D-8`, `D-16` and `D-24` steps on one shortest path. They are exactly 8 steps apart, and `3 * (D-24) >= D` whenever `D >= 36`.
- **Never blocks the way**: floor is at least 2 tiles wide, so a tile's neighbours stay connected through the tiles around it. Those are within 2 steps, so none holds another site. The 0.5 m body radius leaves at least 2.5 m on the open side.

## Data Flow

    seed -> MapGenerator -> generator_sites -> Labyrinth: Generators/Generator0..3
    Cat.try_attack -> _swing.rpc(ids) -> server: reach check -> Health.take_damage
      -> _apply_health on every peer -> generator.health.died -> LevelObjective: counter
           last one: every peer shows "Victory"; server: EnemySpawner.clear_enemies()
    Enemy died -> 10 s -> _fill_slot(slot): returns if that generator is destroyed

Checking when the timer fires is how pending replacements are cancelled.

## Interfaces / Contracts

```gdscript
# MapLayout
var generator_sites: Array[Vector2i]
# MapGenerator
const GENERATORS := 4
const GENERATOR_SPACING := 8
const GENERATOR_SALT := 0x67656E
static func _pick_far_tiles(layout: MapLayout, rng: RandomNumberGenerator,
		count: int, spacing: int, divisor: int) -> Array[Vector2i]  # distance * divisor >= D

class_name EnemyGenerator extends StaticBody3D   # layer 2, mask 0; group "generators"
@export var max_health: int = 150   # Health.setup() before entering the tree
var index: int
var health: Health                  # death is health.died
var hit_id: int                     # read-only: -1 - index

# Cat
func _sword_targets() -> Array[Node3D]           # enemies and generators
static func _hit_id(target: Node3D) -> int

class_name LevelObjective extends CanvasLayer
signal completed                    # at most once, only from a generator's death
@export var generators: Node3D

# EnemySpawner
func clear_enemies() -> void        # server only
```

- **Ordering**: `LevelObjective` and `EnemySpawner` read `Generators` in `_ready()` or later, after `_enter_tree()` has filled it.
- **No generators**: `LevelObjective` logs an error, hides and never completes.
- **Enemy position**: enemies appear at the generator's center and walk out; they ignore layer 2.
- **Look**: glowing top above the 1.5 m walls; a health label and a damage flash on `health.changed`, on every peer. Counter at the top; "Victory" in the upper third, clear of the centered respawn countdown; its controls ignore the mouse.
- **Arena**: its markers are not generators, so it behaves as before.

## File Changes

| File | Action | PR |
|---|---|---|
| `scripts/map/map_generator.gd`, `map_layout.gd` | Modify: sites; enemy spawns removed in PR 3 | 1, 3 |
| `scripts/enemy/enemy_generator.gd`, `scenes/enemy/enemy_generator.tscn` | Create | 2 |
| `scripts/player/cat.gd` | Modify: shared targets | 2 |
| `scripts/map/labyrinth.gd`, `scenes/levels/labyrinth.tscn` | Modify: generators (2); objective, spawner wiring, `slot_count = 4`, no `EnemySpawnPoints` (3) | 2, 3 |
| `scripts/ui/level_objective.gd`, `scenes/ui/level_objective.tscn` | Create | 3 |
| `scripts/net/enemy_spawner.gd` | Modify: alive check, `clear_enemies()` | 3 |
| `scripts/map/map_builder.gd` | Modify: drop enemy markers | 3 |
| `test/unit/` | Create `test_enemy_generator.gd`, `test_level_objective.gd`; modify the tests of changed files | 1-3 |

## Testing Strategy

Strict TDD with `bash tools/run_tests.sh`: add an empty stub, see the assertion fail, implement, refactor. Keep tests independent of the implementation's helpers.

| PR | Behavior | Test |
|---|---|---|
| 1 | Placement | 200 seeds: 4 walkable sites meeting both distances, outside the start room; floor stays connected with all 4 removed |
| 1 | Fallback | 37-tile corridor (`D = 36`), 20 RNG seeds: always steps 12, 20, 28, 36 |
| 1 | Determinism | Same seed, same sites despite global `randi()`; golden maze checksum unchanged |
| 2 | Damage | Six hits destroy it; out-of-reach, repeated and early swings are rejected as for enemies |
| 2 | Ids | Enemy 0 and generator 0 side by side: each id damages only its own target |
| 2 | Body | Blocks a cat, not an enemy; a destroyed one blocks neither |
| 2 | Network | Loopback: a client's swing lowers health on both peers; a client cannot change it directly |
| 3 | Production | 4 enemies at the sites; replacement after the delay; none if the generator falls before or during it; its living enemy stays |
| 3 | Objective | Counter drops per generator; completes once, at the last; never with zero generators |
| 3 | Victory | Enemies cleared and none return; cats still move and respawn; loopback: client sees the same counter and victory |
| 3 | Arena | Existing 3-slot tests pass unchanged |

**Manual**: two windows agree on health, counter and victory; glow visible behind walls; cats do not snag on generators.

## Threat Matrix

N/A: no routing, shell, subprocess, VCS/PR automation, executable-file classification, or process-integration boundary.

## Migration / Rollout

Archive the three earlier changes in a separate PR first. Then three stacked PRs, each passing on its own. Sizes are estimated additions plus deletions; recount with `git diff --numstat`.

| PR | Code and tests | Planning docs | Total |
|---|---|---|---|
| 1. Sites | 180 | 420: proposal, design, tasks, `enemy-generators` spec | 600 |
| 2. Destructible generators | 360 | 50: `combat` delta, ticks | 410 |
| 3. Production and victory | 400 | 120: `level-objective` spec, `enemy` and `labyrinth` deltas, ticks | 520 |

After PR 2 generators can be destroyed but have no effect yet; do not release between PRs 2 and 3. If PR 1 passes 760, move part of the spec to PR 2. Revert in reverse order. All players need the same build; no data migration.

## Open Questions

None blocking. Assumed while the owner is away:

- 8 steps of spacing and the 0.5 m radius are starting values. More than 8 steps breaks the fallback proof at `D = 40`.
- As with enemies, a modified client can hit through walls.
