# Proposal: Procedural Labyrinth

## Intent

Every game uses the same open arena: nothing to explore, no cover, no place for future objectives. Each game should start in a different connected labyrinth, identical for all players, where enemies can reach cats around walls.

## Scope

### In Scope
- Seeded labyrinth with loops, a few rooms and a start room
- Host picks the seed; all peers build the same map
- 6 cat spawns in the start room, enemy spawns far away
- Enemies route around walls
- Query for walkable cells

### Out of Scope
- Enemy generators, healing pickups
- Lobby seed entry, x-ray silhouettes, tall walls, minimap
- Aggro radius, late join, exit or win condition

## Capabilities

### New Capabilities
- `labyrinth`: generation guarantees, geometry, spawns, walkable-cell query

### Modified Capabilities
- `network-session`: game start carries the map seed
- `enemy`: chase follows a walkable route. Its base spec is still in `changes/combat-foundation/specs/`; archive that first.

## Approach

- **Grid**: one tile grid drives geometry, pathfinding and placement. 4 m corridors, 2 m thick walls, about 50 x 50 m.
- **Generation**: recursive backtracker, some dead ends opened, rooms carved; private RNG, integers only.
- **Geometry**: built in code; 1.5 m walls keep cats visible.
- **Network**: `_load_game` sends only the seed. The map is built before the level reports ready.
- **Pathfinding**: server-only `AStarGrid2D`; straight chase when no map is set.

## Affected Areas

| Area | Impact | Description |
|---|---|---|
| `scripts/map/` | New | Layout, generator, builder, navigator |
| `scenes/levels/labyrinth.tscn` | New | Default level, with respawn countdown |
| `scripts/net/network_manager.gd` | Modified | Seed, level path |
| `scripts/enemy/enemy.gd`, `scripts/net/enemy_spawner.gd` | Modified | Navigation |
| `test/unit/` | New/Modified | Tests first |

## Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| Peers build different maps | Low | Same build; determinism tests |
| Enemies camp the start room | Med | Distant spawns; playtest |
| Enemies snag on corners | Med | Tile-center routes; manual check |
| Modified client hits through walls | Low | Accepted |

## Rollback Plan

Revert the PR that switches the default level; `test_arena.tscn` stays and returns as default. No saved data.

## Dependencies

- PRs #8 and #9 land first

## Success Criteria

- [ ] Across many seeds: same seed, same map; all floor connected; loops exist; spawns walkable
- [ ] Two windows show the same map; a new game shows another
- [ ] An enemy reaches a cat behind a U-shaped wall
- [ ] Cats stay visible beside walls
- [ ] `bash tools/run_tests.sh` passes

## Assumptions (owner away)

- Random map per game, same size for any player count.
- Cats respawn in the start room.
- Still 3 enemies, each targeting the nearest cat by straight-line distance.
- Three stacked PRs (map data, level, integration), each within 800 lines including planning docs.
