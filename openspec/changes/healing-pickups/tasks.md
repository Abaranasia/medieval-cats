# Tasks: Healing Pickups

## Review Workload Forecast
Estimate: ~740 changed lines (planning 330 with ticks, production 160, tests 250) of the 800 budget. Delivery: auto-chain; one PR, thin margin.
Decision needed before apply: No
Chained PRs recommended: No
Chain strategy: stacked-to-main
400-line budget risk: High

| Unit | Likely PR | Focused test | Runtime harness | Rollback boundary |
|---|---|---|---|---|
| Healing pickups | One PR on the level-objective branch | `bash tools/run_tests.sh` | ENet loopback test; two windows (owner) | Revert the PR; no saved data |

Fallback split if the forecast passes 780: PR 1 = phase 1 plus planning docs (~420); PR 2 = phases 2-5 (~330), stacked on PR 1. Each passes the suite alone.

Order is sequential (one writer, no parallel tasks). Strict TDD: each RED adds an empty stub and must fail on an assertion.

## 1. Placement (Requirement: Placement)
- [x] 1.1 RED `test/unit/test_map_generator.gd`: 200 seeds give 4 distinct walkable sites, >=8 steps apart, outside start room and generator sites, with >=356 candidates (counted without generator helpers).
- [x] 1.2 RED same file: same seed repeats sites despite global `randi()`; existing maze and generator-site checksums pass unedited.
- [x] 1.3 GREEN/REFACTOR `scripts/map/map_layout.gd`, `map_generator.gd`: add `healing_sites`, constants, salted RNG; extract `_pick_spaced`, keeping RNG draw order.

## 2. Healing and flash (Requirement: Authoritative health)
- [x] 2.1 RED `test/unit/test_health.gd`: 30 to 70, 80 to 100; dead, full and non-positive heals emit nothing.
- [x] 2.2 GREEN `scripts/combat/health.gd`: `is_hurt()`, server-only `heal()` via `_apply_health`.
- [x] 2.3 RED `test/unit/test_cat_health.gd`: partial heal updates the label without flashing; next damage flashes.
- [x] 2.4 GREEN `scripts/player/cat.gd`: store health, flash only on a drop.

## 3. Pickup (Requirements: Collection and healing, Return)
- [x] 3.1 RED `test/unit/test_healing_pickup.gd`: heals one cat once; full, dead, distant and queued-for-deletion cats leave it; heals a cat hurt while standing; nearest of two, tie by tree order.
- [x] 3.2 RED same file: no heal before 20 s; then returns in place and heals a waiting hurt cat.
- [x] 3.3 GREEN `scripts/pickups/healing_pickup.gd`, `scenes/pickups/healing_pickup.tscn`: exports, server-only physics tick, reliable `_set_available`.
- [x] 3.4 Recount with `git diff --numstat` plus untracked files, adding phases 4-5; above 780, apply the fallback split.

## 4. Level (Requirements: Placement, Return, Visibility)
- [x] 4.1 RED `test/unit/test_labyrinth.gd`: `Pickups/Pickup0..3` match sites and work after victory; `test_arena.tscn` has none; glow sits above walls.
- [x] 4.2 GREEN `scripts/map/labyrinth.gd`, `scenes/levels/labyrinth.tscn`: `_build_pickups()` in `_enter_tree()`; green sphere and floor disc, no collision.

## 5. Network and verification (Requirement: Visibility)
- [x] 5.1 `test/unit/test_client_authority.gd` loopback: peers agree on health and visibility through use and return; client cannot heal or call `_set_available` on host. Keep cat copies co-located; move both away before return. Fix in phase 3 files if it fails.
- [x] 5.2 Run `bash tools/run_tests.sh`; final size check; leave `addons/gut/**/*.import` out.
- [ ] 5.3 Manual (owner): two windows agree; glow shows behind walls; 40 health and 20 s feel right.
