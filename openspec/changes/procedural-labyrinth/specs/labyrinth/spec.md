# Labyrinth Specification

## Purpose

The seeded map each game is played on.

## Requirements

### Requirement: Deterministic generation
The same seed on the same build MUST produce the same map and spawn points; different seeds SHOULD produce different maps.

#### Scenario: Repeat and vary
- GIVEN seeds A and B, A different from B
- WHEN maps are generated for A, A again, and B
- THEN both A maps are identical and the B map differs

### Requirement: Layout guarantees
Every map MUST be about 50 x 50 m with a closed outer boundary, fully connected floor, corridors at least 4 m wide, walls at least 2 m thick, a start room, at least 2 other rooms (each room at least 10 x 10 m), and at least one loop (a wall structure surrounded by floor).

#### Scenario: Many seeds
- GIVEN 100 different seeds
- WHEN each map is generated
- THEN every map meets all guarantees above

### Requirement: Geometry
The map MUST have floor and walls that match its walkable cells. Walls MUST block cats and enemies and SHOULD be about 1.5 m high so cats stay visible.

#### Scenario: Wall blocks
- GIVEN a cat beside a wall
- WHEN it moves into the wall
- THEN it does not pass through

#### Scenario: Visibility
- GIVEN a cat centered in a corridor behind a camera-side wall
- WHEN viewed through the game camera
- THEN most of the cat, including its head, is visible

### Requirement: Spawn points
Every map MUST provide 6 distinct cat spawns in the start room and at least 3 enemy spawns, all walkable. Each enemy spawn MUST be, by walking distance from the start room, at least half as far as the farthest walkable cell. Cats MUST spawn and respawn in the start room.

#### Scenario: Placement
- GIVEN any generated map
- WHEN spawn points are inspected
- THEN all meet the count, walkability and distance rules

#### Scenario: Respawn
- GIVEN a cat that died far from the start room
- WHEN it respawns
- THEN it appears in the start room

### Requirement: Walkable-cell query
The map MUST expose its walkable cells and answer whether a world position is walkable.

#### Scenario: Query
- GIVEN a generated map
- WHEN a floor, a wall, and an out-of-bounds position are queried
- THEN only the floor position is walkable

### Requirement: Default level
Games MUST start in the labyrinth and MUST keep existing gameplay feedback, including the respawn countdown. Opened without a session, the level SHOULD still build a playable map.

#### Scenario: Standalone
- GIVEN no active session
- WHEN the level is opened
- THEN a map meeting the layout guarantees is built
