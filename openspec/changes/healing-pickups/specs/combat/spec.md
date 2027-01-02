# Delta for Combat
Base: `openspec/changes/combat-foundation/specs/combat/spec.md` (unarchived). Archive `combat-foundation`, `death-feedback`, then `enemy-generators` before this change.

## MODIFIED Requirements

### Requirement: Authoritative health
Only the server MUST change health: damage through a single damage path, healing through a server-only heal that ignores the dead and never exceeds maximum. All peers MUST show the same current health on a label and MUST flash only on damage. Peers MUST NOT assume a fixed maximum health.
(Previously: health had only a damage path; healing did not exist.)
#### Scenario: Damage replicates
- GIVEN an enemy with health 5, WHEN the server applies 2 damage, THEN every peer shows 3
#### Scenario: Lethal damage
- GIVEN health 1, WHEN 3 damage is applied, THEN health is 0, death happens exactly once, and later damage is ignored
#### Scenario: Partial heal does not flash
- GIVEN a cat below maximum, WHEN the server heals it to a value still below maximum, THEN every peer shows the new value without a flash
#### Scenario: Dead are not healed
- GIVEN health 0, WHEN a heal is applied, THEN health stays 0 and the cat stays dead
