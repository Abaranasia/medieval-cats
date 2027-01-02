# Delta for Combat

Base: `openspec/changes/combat-foundation/specs/combat/spec.md` (unarchived). Archive `combat-foundation`, then `death-feedback`, before this change.

## MODIFIED Requirements

### Requirement: Sword swing
A living cat MUST swing in its facing direction on `attack`, at most once per cooldown. All peers MUST see the swing. One swing MUST damage each enemy and generator in its arc at most once, and MUST NOT damage cats.
(Previously: only enemies took damage.)

#### Scenario: Multi-target swing
- GIVEN two enemies, a generator and a cat in the arc
- WHEN the cat attacks
- THEN each enemy and the generator take damage once and the other cat takes none

#### Scenario: Cooldown
- GIVEN a cat that just swung
- WHEN it attacks again within the cooldown
- THEN no swing or damage occurs

### Requirement: Hit validation
The attacker's client MUST detect hits. The server MUST accept a hit only if the sender owns a living attacker, the target is a living enemy or generator, it is within range plus tolerance, and the swing respects the cooldown. The server MUST accept a swing arriving up to 0.15 s early (configurable tolerance) to absorb jitter, while the average rate stays capped at one per cooldown. The server MUST NOT re-check the arc. A hit MUST damage only the target it names.
(Previously: only enemies were valid targets.)

| Case | Result |
|---|---|
| Valid hit, attacker-visible but off-arc on server | Accepted |
| Out of range, dead attacker or target (including destroyed generator), target neither enemy nor generator | Rejected |
| New swing earlier than the cooldown minus the 0.15 s tolerance, or same target twice in one swing | Rejected |

#### Scenario: Server rejects
- GIVEN any rejected case above
- WHEN the hit reaches the server
- THEN health is unchanged and no error is raised
