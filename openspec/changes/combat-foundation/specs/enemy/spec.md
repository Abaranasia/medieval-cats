# Enemy Specification

## Purpose

A basic melee chaser, owned by the server and replicated to all peers.

## Requirements

### Requirement: Spawning and respawn
The server MUST maintain a configurable number of enemy slots (default 3). A dead enemy MUST be removed on all peers and replaced after a configurable delay (default 10 s). Stats MUST be assigned at spawn, not hard-coded.

#### Scenario: Initial spawn
- GIVEN default settings
- WHEN every player has loaded the level (`NetworkManager.all_players_ready`)
- THEN every peer sees 3 enemies

#### Scenario: Respawn
- GIVEN one enemy dies
- WHEN 10 s elapse
- THEN a full-health enemy appears on all peers, and the count never exceeds 3

#### Scenario: Custom stats
- GIVEN an enemy spawned with max health 9
- WHEN peers observe it
- THEN each shows 9

### Requirement: Chase
An enemy MUST move toward the nearest living cat, and every peer MUST see its movement. It MUST NOT target dead or disconnected cats.

#### Scenario: Retarget
- GIVEN an enemy chasing cat A, with living cat B
- WHEN A dies or disconnects
- THEN it chases B

#### Scenario: No target
- GIVEN no living cats
- WHEN the enemy updates
- THEN it neither moves nor attacks

### Requirement: Telegraphed melee attack
An enemy in attack range MUST show a windup tint on all peers before striking. The server MUST decide the hit only when the windup ends, using positions at that moment, and apply damage through the single damage path.

#### Scenario: Hit
- GIVEN a living cat in range
- WHEN the windup ends
- THEN that cat takes damage once

#### Scenario: Escape
- GIVEN a windup in progress
- WHEN the cat leaves range before it ends
- THEN no damage is applied

#### Scenario: Interrupted by death
- GIVEN a windup in progress
- WHEN the enemy dies
- THEN no damage is applied
