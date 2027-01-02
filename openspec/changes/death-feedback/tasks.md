# Tasks: Death Feedback and Respawn Fix

## Review Workload Forecast

| Field | Value |
|-------|-------|
| Estimated changed lines | PR 1 ~600 (incl. ~400 SDD docs), PR 2 ~380; ~980 total (budget 800 per PR) |
| 400-line budget risk | High |
| Chained PRs recommended | Yes |
| Suggested split | PR 1 (life filter) -> PR 2 (corpse, countdown) |
| Delivery strategy | auto-forecast (no decision needed) |
| Chain strategy | stacked-to-main |

Decision needed before apply: No
Chained PRs recommended: Yes
Chain strategy: stacked-to-main
400-line budget risk: High

### Suggested Work Units

| Unit | Goal | PR | Focused test | Runtime harness | Rollback |
|------|------|----|--------------|-----------------|----------|
| 1 | Reliable respawn position | PR 1 | `bash tools/run_tests.sh` | Loopback host/client in GUT | Revert PR 2, then PR 1 |
| 2 | Death feedback | PR 2, after PR 1 merges | same | Task 2.8 (manual) | Revert PR 2 |

Every code task: RED (fails on an assertion, not a parse error; stub new symbols), GREEN, refactor. Tests, code and `.uid` files share a commit. `[P]` = parallel with adjacent `[P]`; others are sequential.

## PR 1: Life-tagged positions

- [x] 1.1 Mark check 2.7 passed in `openspec/changes/combat-foundation/tasks.md`; leave 2.8 open.
- [x] 1.2 Add `Cat.life`, `respawn_at(new_position, new_life)` and the `life` argument to `_respawn_cat` (`cat.gd`, `player_spawner.gd`), no filter yet; update existing calls in `test_player_spawner.gd` and `test_client_authority.gd`. [Cat death and respawn]
- [x] 1.3 RED: stale-position loopback test in `test_client_authority.gd` (design steps 1-5); host must return to (9, 0, 9). [Movement sync: stale update]
- [x] 1.4 RED: in `test_cat_health.gd`, at life 1, lives 0 and 2 are ignored and 1 applies; three `ALWAYS` replicated properties. [Movement sync]
- [x] 1.5 GREEN: `sync_life_position: Vector4` with exact-match setter in `cat.gd`; replicate it instead of `sync_position` in `scenes/player/cat.tscn`.
- [x] 1.6 Loopback tests: update ahead of respawn; three timer respawns each for client-owned and host-owned cats, remote follows. [Update ahead of respawn, Repeated deaths]
- [x] 1.7 Run `bash tools/run_tests.sh`; confirm diff is within 800 lines.

## PR 2: Corpse and countdown

Branch from updated `main`.

- [x] 2.1 [P] RED then GREEN: `CatVisuals.set_down()` in `cat_visuals.gd` (-90° Z, offset `(-0.7, 0.34, 0)`, cancels swing, `_process` returns early); tests in `test_cat_health.gd`/`test_cat_swing.gd`: no mesh below floor, upright after restore. [Corpse pose]
- [x] 2.2 [P] RED then GREEN: `scripts/ui/respawn_countdown.gd`, `scenes/ui/respawn_countdown.tscn`, `test/unit/test_respawn_countdown.gd`: centered "Respawning in N", 5.0/4.0/-3 show 5/4/1, hides on restore, restarts on second death, `MOUSE_FILTER_IGNORE`. [Respawn countdown]
- [x] 2.3 RED then GREEN in `cat.gd`: `_on_health_changed` calls `set_down` before the full-health return; `collision_layer` 0 when dead, scene value on restore; `test_move` tests blocked/free/blocked. [Corpse does not block]
- [x] 2.4 RED: arena countdown resolves (`test_player_spawner.gd`); set `countdown` in the spawner helpers there and in `test_client_authority.gd`.
- [x] 2.5 GREEN: `@export var countdown` in `player_spawner.gd` (`push_error` if missing), call `track()` for the local cat only; instance in `scenes/levels/test_arena.tscn` with `node_paths`.
- [x] 2.6 Loopback: client copy of the corpse matches and stands up; client death shows only the client's countdown. [Death is visible everywhere, Default delay]
- [x] 2.7 Run `bash tools/run_tests.sh`; confirm diff is within 800 lines.
- [ ] 2.8 OWNER, manual, 3 windows: every window shows the corpse then the cat standing at spawn; only the dead player sees 5 to 1; walk through corpse; living cats collide; no floor sinking.
