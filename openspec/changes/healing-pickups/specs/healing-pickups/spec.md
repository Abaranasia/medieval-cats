# Healing Pickups Specification

## Purpose
Labyrinth objects that restore a hurt cat's health. "Server" means the host peer. Heal amount (40), return delay (20 s) and collection radius MUST be configurable; the pickup count is fixed at 4.

## Requirements

### Requirement: Placement
Each labyrinth map MUST have 4 pickups on distinct walkable tiles, spread apart, outside the start room and off generator sites. Sites MUST depend only on the map seed and stay fixed for the game. Adding them MUST NOT change a seed's layout or generator sites. `test_arena.tscn` MUST have none.
#### Scenario: Valid on every seed
- GIVEN many map seeds, WHEN sites are chosen, THEN each seed has 4 sites meeting every placement rule
#### Scenario: Repeatable
- GIVEN one seed, WHEN sites are chosen twice, THEN the sites, layout and generator sites are identical

### Requirement: Collection and healing
The server alone MUST decide collection, continuously, for any living cat below maximum health within the radius of an available pickup. One use MUST heal exactly one cat by the heal amount, capped at maximum, and mark the pickup used. Full-health and dead cats MUST leave it available.
#### Scenario: Partial and capped heal
- GIVEN maximum 100 and health 30 or 80, WHEN the cat takes a pickup, THEN health is 70 or 100 respectively
#### Scenario: Not needed
- GIVEN a full-health or dead cat, WHEN it is on a pickup, THEN health and pickup are unchanged
#### Scenario: Hurt while standing
- GIVEN a full-health cat on a pickup, WHEN it takes damage and survives, THEN it is healed without moving off
#### Scenario: Two cats together
- GIVEN two hurt cats reach one pickup together, WHEN the server resolves it, THEN only one is healed

### Requirement: Return
A used pickup MUST NOT heal. It MUST become available at the same site after the return delay. Pickups MUST keep working after victory.
#### Scenario: Returns after delay
- GIVEN a pickup used 20 s ago, WHEN the delay elapses, THEN it is available at the same site
#### Scenario: Still unavailable
- GIVEN a used pickup and a hurt cat on it, WHEN the delay has not elapsed, THEN the cat is not healed
- AND it is healed once the pickup returns, if still there, alive and hurt

### Requirement: Visibility
Every peer MUST show each available pickup as a green glow visible above the walls, and MUST hide it while used.
#### Scenario: State matches on all peers
- GIVEN several peers, WHEN a pickup is used and later returns, THEN every peer hides it and then shows it
