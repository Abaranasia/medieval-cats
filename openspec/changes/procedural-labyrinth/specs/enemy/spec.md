# Delta for enemy

Base spec: `openspec/changes/combat-foundation/specs/enemy/spec.md`. Archive `combat-foundation` before this change.

## MODIFIED Requirements

### Requirement: Chase
An enemy MUST move toward the nearest living cat (by straight-line distance), and every peer MUST see its movement. It MUST NOT target dead or disconnected cats. On a map with walls it MUST follow a walkable route around them and MUST track the target as it moves. Without map data it MUST move straight toward the target.
(Previously: movement toward the target ignored walls.)

#### Scenario: Retarget
- GIVEN an enemy chasing cat A, with living cat B
- WHEN A dies or disconnects
- THEN it chases B

#### Scenario: No target
- GIVEN no living cats
- WHEN the enemy updates
- THEN it neither moves nor attacks

#### Scenario: Around a wall
- GIVEN a stationary cat behind a U-shaped wall from an enemy
- WHEN the enemy chases
- THEN it reaches attack range without getting stuck

#### Scenario: Target moves
- GIVEN an enemy following a route
- WHEN the cat moves to another corridor
- THEN the enemy's route leads to the new position

#### Scenario: No map
- GIVEN a level without map data
- WHEN the enemy chases
- THEN it moves straight toward the cat
