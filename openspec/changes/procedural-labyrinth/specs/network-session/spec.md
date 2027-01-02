# Delta for network-session

## ADDED Requirements

### Requirement: Map seed at game start
On game start the host MUST choose a new random map seed and deliver it to every peer. Each peer MUST build its map from that seed before reporting the level ready. Clients MUST NOT choose the seed.

#### Scenario: Same map everywhere
- GIVEN a lobby with a host and a client
- WHEN the host starts the game
- THEN both show the same map

#### Scenario: New game, new map
- GIVEN a finished session
- WHEN the host starts another game
- THEN a newly chosen seed is used

#### Scenario: Spawn after map
- GIVEN a peer that has not finished building its map
- WHEN the other peers are ready
- THEN no cats or enemies spawn until it reports ready
