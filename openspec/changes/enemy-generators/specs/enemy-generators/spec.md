# Enemy Generators Specification

## Purpose

Destructible sources of enemies in the labyrinth. "Server" means the host peer. Health and delays MUST be configurable; the generator count is fixed.

## Requirements

### Requirement: Placement
A map MUST have 4 generators. Sites MUST be walkable, outside the start room, at least 16 m apart by walking (8 tile steps), and at least one third of the farthest walking distance from the start room. The same seed MUST give the same sites. Placement MUST NOT change the maze or cat spawns a seed produced before.

#### Scenario: Many seeds
- GIVEN 100 seeds
- WHEN each map is generated twice
- THEN sites match, meet every rule, and maze and cat spawns are unchanged

### Requirement: Presence
All peers MUST see each generator at its site. It MUST block cats but not enemies, and SHOULD be noticeable above walls.

#### Scenario: Collision
- GIVEN a living generator
- WHEN a cat and an enemy move into it
- THEN only the cat is stopped

### Requirement: Health and destruction
Each generator MUST have 150 health, changed only by the server, and shown identically on all peers with a damage flash. At 0 it MUST be destroyed on all peers, permanently. It MUST NOT attack or heal.

#### Scenario: Destruction
- GIVEN a full-health generator
- WHEN it takes six default sword hits
- THEN it is destroyed on every peer and stays destroyed

### Requirement: Enemy production
Each living generator MUST keep at most one living enemy, appearing at its site: the first once all players have loaded, each replacement 10 s after the previous one dies. Destroying a generator MUST cancel its pending replacement and MUST NOT remove its living enemy.

#### Scenario: Replacement
- GIVEN 4 living enemies
- WHEN one dies and 10 s elapse
- THEN its generator produces one full-health enemy

#### Scenario: Destroyed while pending
- GIVEN a generator awaiting a replacement
- WHEN it is destroyed
- THEN no replacement appears

#### Scenario: Orphan
- GIVEN a destroyed generator whose enemy lives
- WHEN that enemy dies
- THEN it is not replaced
