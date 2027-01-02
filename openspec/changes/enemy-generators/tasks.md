# Tasks: Enemy Generators

## Review Workload Forecast

| Field | Value |
|-------|-------|
| Estimated changed lines | 1530 total: PR 1 600, PR 2 410, PR 3 520 (planning docs included) |
| Review budget | 800 per PR (set for this change); recount with `git diff --numstat` |
| Suggested split | PR 1 sites -> PR 2 destructible generators -> PR 3 production and victory |
| Delivery strategy | auto-chain |

Decision needed before apply: No
Chained PRs recommended: Yes
Chain strategy: stacked-to-main
400-line budget risk: High

| Unit / PR | Planning files in the PR | Runtime harness | Rollback boundary |
|---|---|---|---|
| 1 | `proposal.md`, `design.md`, `tasks.md`, `specs/enemy-generators/spec.md` | N/A: sites are data only | Site generation |
| 2 | `specs/combat/spec.md`, task ticks | Loopback tests; two windows (owner) | Generator scene, sword targets |
| 3 | `specs/level-objective/spec.md`, `specs/enemy/spec.md`, `specs/labyrinth/spec.md`, task ticks | Loopback tests; two windows (owner) | Objective and wiring; restores marker spawning |

Focused test command for every unit: `bash tools/run_tests.sh` (no per-file filter). Strict TDD: for each RED add an empty stub and see the assertion fail; keep tests independent of implementation helpers.

Prerequisite (separate PR, not part of this change): labyrinth PRs landed; `combat-foundation`, `death-feedback`, `procedural-labyrinth` archived in that order.

Order is sequential: PR 1 -> PR 2 -> PR 3, and tasks within a PR. No parallel writers.

## PR 1: Generator sites

- [x] 1.1 RED `test/unit/test_map_generator.gd` (Placement): 200 seeds give 4 walkable sites outside the start room, >=8 steps apart, `3 * distance >= D`; floor stays connected without them.
- [x] 1.2 RED same file: 37-tile corridor, 20 RNG seeds give steps 12, 20, 28, 36; same seed gives same sites despite global `randi()`; golden maze checksum and cat spawns unchanged (capture before editing).
- [x] 1.3 GREEN `scripts/map/map_layout.gd`, `map_generator.gd`: add `generator_sites`, constants, salted RNG, generalized `_pick_far_tiles` with fallback; enemy spawns keep working.
- [x] 1.4 REFACTOR, run suite, check PR size; above 760 lines, move part of the spec to PR 2.

## PR 2: Destructible generators (Presence, Health and destruction, combat delta)

- [x] 2.1 RED `test/unit/test_enemy_generator.gd`: 150 health, six hits destroy it; blocks a cat, not an enemy; destroyed blocks neither and stays as a node.
- [x] 2.2 GREEN `scripts/enemy/enemy_generator.gd`, `scenes/enemy/enemy_generator.tscn`: layer 2, mask 0, group `generators`, `Health`, `hit_id`, glow above walls, label, damage flash.
- [x] 2.3 RED `test/unit/test_cat_swing.gd`: multi-target swing hits each once, no cats; enemy 0 and generator 0 ids stay separate; out-of-reach, repeated, early and destroyed-target hits rejected.
- [x] 2.4 GREEN `scripts/player/cat.gd`: `_sword_targets()` returning an array, `_hit_id()`, both hit loops use it.
- [x] 2.5 RED `test/unit/test_labyrinth.gd` and loopback in `test_client_authority.gd`: `Generators/Generator0..3` at sites; client swing lowers health on both peers; client cannot change it directly.
- [x] 2.6 GREEN `scripts/map/labyrinth.gd`, `scenes/levels/labyrinth.tscn`: build generators in `_enter_tree()`. Run suite.

Do not release between PRs 2 and 3: generators have no effect yet.

## PR 3: Production and victory (Enemy production, level-objective, enemy and labyrinth deltas)

- [ ] 3.1 RED `test/unit/test_enemy_spawner.gd`: 4 enemies at sites; replacement after 10 s; none if the generator falls before or during the wait; living enemy stays; `clear_enemies()`; arena 3-slot tests unchanged.
- [ ] 3.2 GREEN `scripts/net/enemy_spawner.gd`: generator-alive check in `_fill_slot`, server-only `clear_enemies()`.
- [ ] 3.3 RED `test/unit/test_level_objective.gd`: counter drops per generator; `completed` once at the last; zero generators logs, hides, never completes; controls ignore the mouse.
- [ ] 3.4 GREEN `scripts/ui/level_objective.gd`, `scenes/ui/level_objective.tscn`: counter at top, "Victory" in upper third.
- [ ] 3.5 RED `test_labyrinth.gd`, `test_map_builder.gd`, `test_map_generator.gd`, `test_client_authority.gd`: wiring, no enemy spawns, sites unmoved, client sees same counter and victory, no enemies return, cats move and respawn.
- [ ] 3.6 GREEN `labyrinth.gd`, `labyrinth.tscn`: add objective, spawner uses `Generators`, `slot_count = 4`, clear on completion, remove `EnemySpawnPoints`.
- [ ] 3.7 GREEN `map_generator.gd`, `map_layout.gd`, `map_builder.gd`: remove enemy spawns, markers and obsolete tests. Run suite.

## Manual checks (owner)

- [ ] 4.1 Two windows agree on health, counter and victory.
- [ ] 4.2 Glow visible behind walls; cats do not snag on generators.
