# Delta for Player Replication

## MODIFIED Requirements

### Requirement: Movement sync
The owner's cat position, rotation, and velocity MUST be replicated to all other peers. Remote cats SHOULD be smoothed (interpolated) to avoid visible jitter, and their walk animation MUST follow replicated velocity. Each position update MUST be tied to the cat life (spawn to death, renewed by each respawn) in which it was produced. A peer MUST apply a position only if its life matches the cat's current life on that peer, and MUST ignore it otherwise. Rotation and velocity are cosmetic on remote copies and need not be filtered. Updates from the new life MUST apply normally after respawn.
(Previously: every received update was applied, regardless of death or respawn.)

#### Scenario: Remote movement visible
- GIVEN two peers in a started game
- WHEN peer A walks its cat across the arena
- THEN peer B sees A's cat move along the same path with the walk animation playing

#### Scenario: Idle remote cat
- GIVEN peer A stops moving
- WHEN B observes A's cat
- THEN it stops and returns to idle animation

#### Scenario: Stale update after respawn
- GIVEN a respawned cat
- WHEN an update from its previous life arrives
- THEN its position is unchanged

#### Scenario: Update ahead of respawn
- GIVEN a peer that has not yet processed a respawn
- WHEN a new-life update arrives
- THEN it is ignored, and later ones apply once the respawn is processed

#### Scenario: Repeated deaths
- GIVEN a cat that has died and respawned several times
- WHEN its owner moves it
- THEN every peer sees it move
