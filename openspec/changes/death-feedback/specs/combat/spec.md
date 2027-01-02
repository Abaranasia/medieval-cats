# Delta for Combat

Base: `openspec/changes/combat-foundation/specs/combat/spec.md` (not yet archived). Archive `combat-foundation` before this change.

## ADDED Requirements

### Requirement: Corpse pose
Every peer MUST show a dead cat lying on its side, resting on the floor without sinking into it, until it respawns. The pose MUST NOT be overridden by idle or walk animation. The health label MUST keep showing 0.

#### Scenario: Death is visible everywhere
- GIVEN a living cat seen by several peers
- WHEN its health reaches 0
- THEN every peer shows it lying on its side with label 0

#### Scenario: Respawn stands up
- GIVEN a corpse
- WHEN the cat respawns
- THEN every peer shows it upright with normal animation

### Requirement: Corpse does not block
A corpse MUST NOT block any character. Living cats MUST still collide with each other, including respawned cats.

#### Scenario: Walk through a corpse
- GIVEN a dead cat and a living cat
- WHEN the living cat walks into the corpse
- THEN it passes through

#### Scenario: Collision returns
- GIVEN a respawned cat
- WHEN another living cat walks into it
- THEN they collide

### Requirement: Respawn countdown
While its own cat is dead, a peer MUST show a centered "Respawning in N", where N is the remaining whole seconds, rounded up, of the locally configured respawn delay. N MUST NOT drop below 1 while the cat is dead. The countdown MUST hide on respawn and MUST NOT intercept input. Other peers' deaths MUST NOT show it.

#### Scenario: Default delay
- GIVEN a respawn delay of 5 s
- WHEN the local cat dies
- THEN only that player sees N count 5 to 1

#### Scenario: Late respawn
- GIVEN the countdown shows 1
- WHEN the delay elapses before the respawn arrives
- THEN it stays at 1 until respawn, then hides

#### Scenario: Repeated death
- GIVEN a cat that already respawned once
- WHEN it dies again
- THEN the countdown restarts from the full delay

## MODIFIED Requirements

### Requirement: Cat death and respawn
A dead cat MUST NOT move, attack or take damage. After its own respawn delay it MUST return alive and upright at its spawn point with full health, visible to all peers. The server MUST remain the only decider of respawn.
(Previously: return at "a spawn point", with no upright state or explicit server authority.)

#### Scenario: Death then respawn
- GIVEN a dead cat
- WHEN its respawn delay elapses
- THEN it is upright at its spawn point with full health and accepts input

#### Scenario: All cats dead
- GIVEN every cat is dead
- WHEN each delay elapses
- THEN each cat respawns independently

#### Scenario: Disconnect while dead
- GIVEN a dead client's cat
- WHEN that client disconnects
- THEN the cat is removed, no respawn occurs, and no errors are raised
