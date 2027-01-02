# Delta for Labyrinth

Base: `openspec/changes/procedural-labyrinth/specs/labyrinth/spec.md` (unarchived). Archive `procedural-labyrinth` before this change.

## MODIFIED Requirements

### Requirement: Spawn points
Every map MUST provide 6 distinct cat spawns in the start room, all walkable, and generator sites as defined by `enemy-generators`, which replace enemy spawns. Cats MUST spawn and respawn in the start room.
(Previously: at least 3 enemy spawns, at least half the farthest walking distance away.)

#### Scenario: Placement
- GIVEN any generated map
- WHEN spawn points and sites are inspected
- THEN there are 6 cat spawns, 4 generator sites and no separate enemy spawns

#### Scenario: Respawn
- GIVEN a cat that died far from the start room
- WHEN it respawns
- THEN it appears in the start room
