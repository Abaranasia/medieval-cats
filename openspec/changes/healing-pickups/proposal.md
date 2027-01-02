# Proposal: Healing Pickups

## Intent

Cats only regain health by dying, so one bad fight makes the rest of a life fragile. Healing objects scattered around the labyrinth let hurt players recover and give them a reason to explore.

## Scope

### In Scope
- 4 healing pickups per map, placed from the map seed
- Walking over one heals a hurt, living cat
- A used pickup returns at the same place after a delay

### Out of Scope
- Inventory, healing other cats, enemy drops, other pickup types
- Passive regeneration, scaling by party size
- Moving to a new place on return
- Minimap, final art, sound

## Capabilities

### New Capabilities
- `healing-pickups`: placement, collection, healing, return, visibility

### Modified Capabilities
- `combat`: the server can also heal; only damage flashes

## Approach

- **Placement**: random walkable tiles, spread apart, outside the start room and off generator sites.
- **Collection**: the server detects it by distance. The pickup heals 40 health (two enemy strikes), capped at the maximum, for one cat only.
- **Full health or dead**: the pickup is not used.
- **Return**: 20 s after use.
- **Visibility**: green glow above the walls, hidden on every peer while used.

## Affected Areas

| Area | Impact |
|---|---|
| `scripts/map/map_generator.gd`, `map_layout.gd` | Modified: healing sites |
| `scripts/map/labyrinth.gd`, `scenes/levels/labyrinth.tscn` | Modified: builds pickups |
| `scripts/combat/health.gd` | Modified: healing |
| `scripts/player/cat.gd` | Modified: flash |
| Pickup scene and script | New |
| `test/unit/` | New/Modified, tests first |

## Designer Notes

- Use a separate salted RNG, drawn after the generator sites. Existing golden checksums must not change.
- `_pick_far_tiles` cannot exclude tiles, and its fallback could land on a generator. Prove that 4 sites always fit.
- Build pickups on every peer with fixed names, like generators; no spawner is needed. The server sends the used/available state by reliable RPC.
- `Health` has no heal method. Add a server-only one that ignores dead cats and reuses `_apply_health`.
- `Cat._on_health_changed` flashes whenever health is below maximum, so a partial heal would look like damage.
- Measure from `sync_position`, as enemies do. Check continuously, not on entry: a cat hurt while standing on a pickup should heal.

## Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| Too easy or too hard | Med | Exported values; playtest |
| PR exceeds 800 lines | Low | Estimate 650 with docs; else split out placement |

## Rollback Plan

Revert the PR. No saved data.

## Dependencies

- Stacked on the unmerged generator and objective PRs; they land first
- Archive earlier changes in order before this one

## Success Criteria

- [ ] Across many seeds, sites are repeatable and meet the placement rules
- [ ] All peers see the same health and pickup state
- [ ] Two cats arriving together: only one is healed
- [ ] Full-health and dead cats leave pickups unused
- [ ] `bash tools/run_tests.sh` passes

## Assumptions (owner away)

- "Random" means random places per game, fixed during it.
- Count, amount and delay are starting values to confirm.
- Pickups keep working after victory; `test_arena.tscn` has none.
