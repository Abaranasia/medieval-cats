# Tasks: Combat Foundation

## Review Workload Forecast

| Field | Value |
|-------|-------|
| Estimated changed lines | PR 1a ~310, PR 1b ~780, PR 2 ~300 (budget 800 each) |
| 400-line budget risk | High (PR 1b; little spare against 800) |
| Delivery strategy | auto-chain, owner-decided |

Decision needed before apply: No
Chained PRs recommended: Yes
Chain strategy: stacked-to-main
400-line budget risk: High

### Suggested Work Units

| Unit | Goal | Test | Runtime harness | Rollback |
|------|------|------|-----------------|----------|
| PR 1a | Combat and movement building blocks | `bash tools/run_tests.sh` | None (no gameplay change) | Revert PR 2, PR 1b, then PR 1a |
| PR 1b (after PR 1a merges) | Kill chasers | same | 1.12 | Revert PR 2, then PR 1b |
| PR 2 (after PR 1b merges) | Chasers fight back | same | 2.7 | Revert PR 2 |

Tags: C1 swing, C2 hit validation, C3 health, C4 cat death; E1 enemy spawn, E2 chase, E3 attack; N1 scope delta. `[P]` = parallel with adjacent `[P]`; others sequential.

Every code task: failing test first (RED), implement (GREEN), refactor. Tests, code and `.uid` files share a commit.

## PR 1a: Combat building blocks

- [x] 1.1 [P] `scripts/combat/combat_rules.gd`, `test/unit/test_combat_rules.gd`: reach/arc edges, Y ignored. (C1, C2)
- [x] 1.2 [P] `scripts/combat/swing_cooldown.gd` + test: jitter tolerance, rate cap. (C1, C2)
- [x] 1.3 [P] `scripts/combat/health.gd` + test: clamp, dies once, server-only `take_damage`, `_apply_health` RPC. (C3)
- [x] 1.4 [P] Extract `scripts/net/remote_smoothing.gd` from `scripts/player/cat.gd`; test lerp/snap. (E2)
- [x] 1.5 `scripts/enemy/enemy_brain.gd` + test: chase, stop in reach, INF = no target. (E2)

## PR 1b: Kill a chaser

Branch from updated `main`.

- [x] 1.6 `scripts/enemy/enemy.gd`, `scenes/enemy/enemy.tscn`, `scripts/combat/health_label.gd` + test: nearest cat, retarget, cached server flag, 20 Hz sync, label, flash; layer 3, mask 1,3. (E2, C3)
- [x] 1.7 `scripts/net/enemy_spawner.gd` + test: 3 slots, 10 s replacement with new id, never over 3, stats in spawn data (`_stats_for_spawn`). (E1)
- [x] 1.8 Wire `scenes/levels/test_arena.tscn`: enemies container, markers, spawner with `node_paths=PackedStringArray("spawn_points")`; test references resolve. (E1)
- [x] 1.9 `project.godot`: `attack` on left mouse. `cat.tscn`/`cat.gd`: sword, `cats` group, layer 2, mask 1,2. (C1)
- [x] 1.10 `cat.gd`, `cat_visuals.gd` + `test/unit/test_cat_swing.gd`: cooldown, arc on owner, `_swing` RPC, animation; fur skips sword. (C1)
- [x] 1.11 Server validation in `_swing` + tests: off-arc accepted; far, early, dead, non-enemy, duplicate ids rejected; range from `sync_position`; cats unharmed. (C2)
- [x] 1.12 Manual, 3 instances: 3 enemies and swings visible everywhere; host and client kills; matching health; respawn; retarget on disconnect; non-host cannot change health/enemy state; movement stays immediate; direct IP only. (E1, E2, C3, N1) Owner passed: 3 enemies in all windows, host and client swings, matching health, respawn, client disconnect without errors. Client-write protection is covered by 1.13.
- [x] 1.13 `test/unit/test_client_authority.gd`: a non-server caller cannot change health or enemy state (loopback peers in one GUT run). (C3, N1)
- [x] 1.14 Run tests; confirm diff is within 800 lines.

## PR 2: Chasers fight back

Branch from updated `main`.

- [x] 2.1 `enemy_brain.gd` + test: WINDUP/RECOVER, no strike before windup ends. (E3)
- [x] 2.2 `enemy.gd`, `enemy.tscn` + test: target locked at windup, tint flag, hit decided at end; escape or enemy death means no damage. A locked target that disconnects is checked with `is_instance_valid`: no host crash, no damage. (E3)
- [x] 2.3 `cat.tscn`, `player_spawner.gd` + `test_player_spawner.gd`: `Health` 100, authority 1 after recursive call, `setup`, label, flash. (C3)
- [x] 2.4 `health.gd`, `cat.gd`, `enemy.gd` + `test/unit/test_cat_health.gd`: `restore()`; dead cat cannot move, swing (client and server), be damaged or targeted. (C4, E2)
- [x] 2.5 `player_spawner.gd` + test: 5 s timer, `_respawn_cat` RPC to spawn point, full health; missing cat harmless. The RPC sets `position` and `sync_position` on every peer so remotes and the server never use the stale death position. (C4)
- [x] 2.6 Run tests; check diff size.
- [x] 2.7 Manual, 3 instances: tint visible everywhere; dodging by walking away; all cats dead respawn independently; client disconnects while dead without errors. (C4, E3, N1) Owner passed.
- [ ] 2.8 Manual, 2 machines (LAN/VPN): hit feel. (C2, E3)
