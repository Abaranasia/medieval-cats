# Proposal: Enemy Generators

## Intent

The labyrinth has nothing to achieve: enemies return forever from invisible points and a game never ends. Generators hidden around the map give players a shared goal: find and destroy them all to win.

## Scope

### In Scope
- 4 generators per map, placed from the map seed
- Generators destroyed by the cats' swords
- Generators replace the labyrinth's enemy spawn markers
- On-screen objective counter and victory message

### Out of Scope
- Next level, return to lobby, restart, losing, rewards
- Scaling by party size, aggro radius, generator attacks or healing
- Minimap or direction hints, final art, sound

## Capabilities

### New Capabilities
- `enemy-generators`: placement, health, destruction, enemy production
- `level-objective`: counter, win condition, victory state

### Modified Capabilities
- `combat`: swords also damage generators
- `enemy`: in the labyrinth, generators control spawning
- `labyrinth`: generator sites replace enemy spawns

## Approach

- **Placement**: walkable tiles outside the start room, spread apart, at least a third of the farthest walking distance away. A separate RNG derived from the seed keeps existing mazes unchanged.
- **Destruction**: the server validates hits and owns health (150, six hits). Destroyed generators stay destroyed.
- **Production**: each generator keeps one enemy alive: the first at game start, each replacement 10 s after a death. The cap is therefore 4 enemies, dropping with each generator destroyed. Its living enemy remains; pending replacements are cancelled.
- **Victory**: when the last generator falls, remaining enemies vanish and every player sees "Victory". Cats can keep walking; nothing else happens.

## Affected Areas

| Area | Impact |
|---|---|
| `scripts/map/`, `scenes/levels/labyrinth.tscn` | Modified: sites, wiring |
| `scripts/player/cat.gd` | Modified: sword targets |
| `scripts/net/enemy_spawner.gd` | Modified: production |
| Generator and objective scenes/scripts | New |
| `test/unit/` | New/Modified, tests first |

`test_arena.tscn` keeps its markers and 3 respawning enemies.

## Designer Notes

- Both hit loops in `cat.gd` cast the `enemies` group to `Enemy`; adding a generator to that group would break them. Hit ids must not collide with `enemy_id`.
- Without late join, every peer can build generators from the map with fixed names; `Health` RPCs then work without a spawner.
- Collision layer 2 blocks cats but not enemies, so routes need no change.
- Reach is measured to the center (1.8 m): keep generators narrow.
- A level without generators must not count as won.

## Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| Last generator is hard to find | Med | Glow above walls; playtest |
| Too easy or too hard | Med | Exported values |
| Victory is a dead end | High | Accepted; next level follows later |

## Rollback Plan

Revert the PRs in reverse order; reverting the last restores marker spawning. No saved data.

## Dependencies

- Labyrinth PRs land first
- Archive `combat-foundation`, `death-feedback` and `procedural-labyrinth` first

## Success Criteria

- [ ] Across many seeds, sites are repeatable and meet the placement rules
- [ ] All peers see the same health, counter and victory
- [ ] Destroyed generators produce nothing
- [ ] `bash tools/run_tests.sh` passes

## Assumptions (owner away)

- Counts, health, timing and the post-victory state above are defaults for the owner to confirm.
- Three stacked PRs, each under 800 lines including planning docs: placement; destructible generators; production and victory.
