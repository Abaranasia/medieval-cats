# Delta for Enemy

Base: `openspec/changes/combat-foundation/specs/enemy/spec.md` (unarchived). Archive `combat-foundation`, then `procedural-labyrinth`, before this change.

## MODIFIED Requirements

### Requirement: Spawning and respawn
On a level without generators, the server MUST maintain a configurable number of enemy slots (default 3). On a level with generators, production MUST follow the `enemy-generators` specification instead. A dead enemy MUST be removed on all peers and replaced, where replacement applies, after a configurable delay (default 10 s). Stats MUST be assigned at spawn, not hard-coded.
(Previously: every level used enemy slots.)

#### Scenario: Initial spawn
- GIVEN default settings on a level without generators
- WHEN every player has loaded the level (`NetworkManager.all_players_ready`)
- THEN every peer sees 3 enemies

#### Scenario: Respawn
- GIVEN one enemy dies on a level without generators
- WHEN 10 s elapse
- THEN a full-health enemy appears on all peers, and the count never exceeds 3

#### Scenario: Custom stats
- GIVEN an enemy spawned with max health 9
- WHEN peers observe it
- THEN each shows 9
