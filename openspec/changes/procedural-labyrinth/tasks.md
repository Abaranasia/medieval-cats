# Tasks: Procedural Labyrinth

## Review Workload Forecast

| Field | Value |
|-------|-------|
| Estimated changed lines | PR 1 ~700, PR 2 ~515, PR 3 ~500 (planning docs counted) |
| Budget | 800 per PR (`openspec/config.yaml`); total exceeds 400 and 800 |
| Suggested split | PR 1 map data, PR 2 level, PR 3 integration |
| Delivery strategy | auto-chain (three stacked PRs, as designed) |

Decision needed before apply: No
Chained PRs recommended: Yes
Chain strategy: stacked-to-main
400-line budget risk: High

### Suggested Work Units

All units run `bash tools/run_tests.sh`; focus with the files named.

| Unit | Goal | Focused tests | Runtime harness | Rollback |
|------|------|---------------|-----------------|----------|
| PR 1 | Map data | `test_map_generator.gd` | N/A: no scene | Revert `scripts/map/` |
| PR 2 | Level, run directly | `test_map_builder.gd`, `test_labyrinth.gd` | Run `labyrinth.tscn` | Revert PR 2; arena stays default |
| PR 3 | Default level | `test_map_navigator.gd`, `test_game_start.gd`, `test_enemy*.gd` | Two windows | Revert PR 3; arena returns |

## Rules for apply

- Strictly sequential: PR 1, PR 2, PR 3; within a PR, in order.
- RED: add an empty stub, then see an assertion fail (not a parse error).
- Before each PR, count `git diff --numstat` plus new files against its base. Exclude unrelated `addons/gut/*.import` changes.

## PR 1: Map data

- [x] 1.1 Confirm PRs #8 and #9 landed; if not, base PR 1 on their branch.
- [x] 1.2 RED: `test/unit/test_map_generator.gd`: tile/world round trip; wall and out-of-bounds not walkable; `walkable_cells()` row-major (walkable-cell query).
- [x] 1.3 GREEN: create `scripts/map/map_layout.gd` per design contracts, without spawn fields.
- [x] 1.4 RED: over 200 seeds: 25x25, solid border, flood fill, open 2x2 blocks, 3 open rooms, 3+ interior wall groups (layout guarantees).
- [x] 1.5 RED: same seed matches despite global `randi()`; seeds 1-20 not all equal (deterministic generation).
- [x] 1.6 GREEN: create `scripts/map/map_generator.gd`, design steps 1-3, private RNG, `randi_range` only.
- [x] 1.7 REFACTOR; add golden checksum for one seed once 1.4-1.5 pass.
- [x] 1.8 If PR 1 exceeds 760 lines, move room carving to PR 2 (re-record golden there). Not triggered: rooms stay in PR 1.

## PR 2: Level, run directly

- [x] 2.1 RED: extend `test_map_generator.gd`: 6 distinct start-room cat tiles 4 m apart; 3 walkable enemy tiles, 6 steps apart, at least `D/2`; same seed, same spawns (spawn points).
- [x] 2.2 GREEN: add spawn fields, `distances_from()`, design steps 4-5 with shortest-path fallback.
- [x] 2.3 RED: `test/unit/test_map_builder.gd`: rectangles cover each wall once, no floor; shapes match, 1.5 m high; moving body stops (geometry).
- [x] 2.4 GREEN: create `scripts/map/map_builder.gd` (floor, merged walls, markers).
- [x] 2.5 RED: `test/unit/test_labyrinth.gd`: standalone map valid, no `push_error`, markers, countdown, 1 cat in start room, 3 enemies; respawn returns to start room (default level).
- [x] 2.6 GREEN: create `scripts/map/labyrinth.gd` (build in `_enter_tree()`, `standalone_seed`, print seed and checksum).
- [x] 2.7 GREEN: create `scenes/levels/labyrinth.tscn` with arena environment, camera, countdown, spawners with `node_paths`.

## PR 3: Integration, default level

- [x] 3.1 RED: `test/unit/test_map_navigator.gd`: U-shaped wall, walkable steps, moved target, no corner cutting, outside points safe (chase).
- [x] 3.2 GREEN: create `scripts/map/map_navigator.gd` (`AStarGrid2D`).
- [x] 3.3 RED: `test_enemy.gd`: reaches cat behind real U wall; no navigator stays stuck (straight chase). `test_enemy_spawner.gd`: first and replacement enemies get navigator.
- [x] 3.4 GREEN: wire `scripts/enemy/enemy.gd` (movement and moving yaw only) and `scripts/net/enemy_spawner.gd`.
- [x] 3.5 RED: `test/unit/test_game_start.gd` (loopback pair): same seed, one level change; level uses it. `test_network_manager.gd`: reset clears seed (map seed).
- [x] 3.6 GREEN: `scripts/net/network_manager.gd`: `map_seed`, `_load_game(new_seed)`, `_change_to_level()`, `LEVEL_SCENE`; use `Callable` if test subclass loses RPC config.
- [x] 3.7 GREEN: `labyrinth.gd` uses session seed, provides server navigator before ready report (spawn after map).
- [x] 3.8 REFACTOR; measure route cost for 3 enemies, cache by tile pair only if needed. Measured: mean 17 us per query, no cache.

## Manual checks (owner)

- PR 2: cats, heads included, visible beside camera-side walls.
- PR 3: two windows show one checksum, a new game another; enemies do not snag on corners or wall seams.
- Before archive: archive `combat-foundation` first.
