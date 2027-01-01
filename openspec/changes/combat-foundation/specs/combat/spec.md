# Combat Specification

## Purpose

Sword attacks, health, death and cat respawn. "Server" means the host peer. Tuning values (health, damage, cooldown, range, tolerance, respawn delay) MUST be configurable.

## Requirements

### Requirement: Sword swing
A living cat MUST swing in its facing direction on `attack`, at most once per cooldown. All peers MUST see the swing. One swing MUST damage each enemy in its arc at most once, and MUST NOT damage cats.

#### Scenario: Multi-target swing
- GIVEN two enemies and one cat in the arc
- WHEN the cat attacks
- THEN each enemy takes damage once and the other cat takes none

#### Scenario: Cooldown
- GIVEN a cat that just swung
- WHEN it attacks again within the cooldown
- THEN no swing or damage occurs

### Requirement: Hit validation
The attacker's client MUST detect hits. The server MUST accept a hit only if the sender owns a living attacker, the target is a living enemy, it is within range plus tolerance, and the swing respects the cooldown. The server MUST accept a swing arriving up to 0.15 s early (configurable tolerance) to absorb jitter, while the average rate stays capped at one per cooldown. The server MUST NOT re-check the arc.

| Case | Result |
|---|---|
| Valid hit, attacker-visible but off-arc on server | Accepted |
| Out of range, dead attacker or target, non-enemy target | Rejected |
| New swing earlier than the cooldown minus the 0.15 s tolerance, or same enemy twice in one swing | Rejected |

#### Scenario: Server rejects
- GIVEN any rejected case above
- WHEN the hit reaches the server
- THEN health is unchanged and no error is raised

### Requirement: Authoritative health
Only the server MUST change health, through a single damage path. All peers MUST show the same current health on a label and flash on damage. Peers MUST NOT assume a fixed maximum health.

#### Scenario: Damage replicates
- GIVEN an enemy with health 5
- WHEN the server applies 2 damage
- THEN every peer shows 3

#### Scenario: Lethal damage
- GIVEN health 1
- WHEN 3 damage is applied
- THEN health is 0, death happens exactly once, and later damage is ignored

### Requirement: Cat death and respawn
A dead cat MUST NOT move, attack or take damage. After its own respawn delay it MUST return alive at a spawn point with full health, visible to all peers.

#### Scenario: Death then respawn
- GIVEN a dead cat
- WHEN its respawn delay elapses
- THEN it is at a spawn point with full health and accepts input

#### Scenario: All cats dead
- GIVEN every cat is dead
- WHEN each delay elapses
- THEN each cat respawns independently

#### Scenario: Disconnect while dead
- GIVEN a dead client's cat
- WHEN that client disconnects
- THEN the cat is removed, no respawn occurs, and no errors are raised
