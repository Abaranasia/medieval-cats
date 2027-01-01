# Proposal: Combat Foundation

## Intent

Cats can move together but have nothing to fight. Add the smallest co-op combat loop: swing a sword, kill a chaser, die, respawn, with every peer seeing the same result.

## Scope

### In Scope
- Fast sword swing in the cat's facing direction
- Health, damage and death for cats and enemies
- Timed cat respawn
- One basic melee chaser with a visible windup
- Minimal feedback: swing, hit flash, windup tint, health label

### Out of Scope
- Block, friendly fire, cat roles, ally revive
- Loot, XP, ranged attacks, HUD, knockback, pathfinding

### Planned Follow-ups (do not build now)

| Follow-up | This slice must avoid |
|---|---|
| Dodge | Damage that bypasses the single server damage path; deciding enemy hits before the windup ends |
| Harder enemies for larger parties | Hard-coded enemy stats; set them at spawn. Clients assuming a fixed max health |

## Capabilities

### New Capabilities
- `combat`: attack, hit validation, health, death, respawn
- `enemy`: spawning, chase, melee attack, replication

### Modified Capabilities
- `network-session`: "Scope limits" currently forbids server-authoritative simulation. Allow it for enemies, health and damage; keep cat movement owner-simulated. Relay and dedicated server stay excluded.

## Approach

- The server owns enemies, health and damage.
- The attacker's client detects sword hits; the server validates target, cooldown and range before applying damage.
- The server decides enemy hits when the windup ends.
- The server requests respawn; the owning client moves its cat.

## Affected Areas

| Area | Impact | Description |
|---|---|---|
| `scripts/player/cat.gd`, `scenes/player/cat.tscn` | Modified | Attack, health, death |
| `scripts/net/player_spawner.gd` | Modified | Server-owned health node |
| `scenes/levels/test_arena.tscn` | Modified | Enemy spawner |
| `project.godot` | Modified | `attack` input |
| `scripts/`, `scenes/` | New | Health, enemy, enemy spawner |
| `test/unit/` | New | Combat rules |

## Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| Code (510-700 lines) plus tests exceeds 800 | High | Forecast in tasks; split or approve an exception |
| Wrong node authority fails only at runtime | Med | Multi-instance check |
| Hits feel unfair under latency | Med | Range tolerance; two-machine test |

## Rollback Plan

Revert the change's commits. No saved data to migrate; movement and lobby return to current behavior.

## Dependencies

- GUT runner (available)

## Success Criteria

- [ ] Any player can kill an enemy; all peers see the same health and death
- [ ] Swings never damage cats
- [ ] The server rejects out-of-range or too-frequent hits
- [ ] A dead cat cannot act, then respawns; disconnecting while dead causes no errors
- [ ] `bash tools/run_tests.sh` passes

## Proposal question round

Confirmed by owner:
- Sword hits favor what the attacker sees, over strict host truth.
- 3 enemies, each respawning about 10 seconds after death; both values adjustable.

Assumed (stated to owner, not objected to):
- One swing hits every enemy in its arc.
- If all cats die, each still respawns on its own timer.
