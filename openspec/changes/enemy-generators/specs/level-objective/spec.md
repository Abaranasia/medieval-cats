# Level Objective Specification

## Purpose

The shared goal of destroying every generator.

## Requirements

### Requirement: Objective counter
On a level with generators, every peer MUST show the number of generators remaining. It MUST NOT intercept input.

#### Scenario: Counting down
- GIVEN 4 generators remain
- WHEN one is destroyed
- THEN every peer shows 3

### Requirement: Victory
The level MUST be won when the last generator is destroyed, and only then. All enemies MUST vanish, none MUST appear afterwards, and every peer MUST show "Victory". Cats MUST still move and respawn.

#### Scenario: Last generator
- GIVEN one generator and living enemies remain
- WHEN it is destroyed
- THEN every peer shows "Victory" and no enemies, even after 10 s

#### Scenario: No generators
- GIVEN a level without generators
- WHEN it is played
- THEN no counter or victory appears
