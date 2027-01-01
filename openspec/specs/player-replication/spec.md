# Delta Spec: player-replication (new)

Per-peer cat spawning, ownership, owner-authoritative movement sync, and local-only camera in the arena.

## Requirements

### Requirement: One cat per peer
On game start the system MUST spawn exactly one cat per connected peer at a distinct spawn point in the arena. The static pre-placed cat MUST NOT exist. Spawning MUST be driven by the host and replicated to all peers; each cat MUST be named/identified by its owner's peer id.

#### Scenario: Cats spawned on start
- GIVEN a lobby with 3 peers
- WHEN the host starts the game
- THEN every peer sees exactly 3 cats at distinct spawn points, each tied to one peer id

#### Scenario: Six players
- GIVEN 6 peers in the lobby
- WHEN the game starts
- THEN 6 cats exist on every peer and the arena provides at least 6 spawn points

### Requirement: Owner authority
Each cat MUST be owned by (multiplayer authority of) its peer. Only the owner MAY read input and simulate movement for that cat; cat logic on non-owning peers MUST skip input handling.

#### Scenario: Input affects only own cat
- GIVEN two peers in a started game
- WHEN peer A presses movement keys
- THEN only A's cat moves under A's input; B's input is not applied to A's cat and vice versa

### Requirement: Movement sync
The owner's cat position, rotation, and velocity MUST be replicated to all other peers. Remote cats SHOULD be smoothed (interpolated) to avoid visible jitter, and their walk animation MUST follow replicated velocity.

#### Scenario: Remote movement visible
- GIVEN two peers in a started game
- WHEN peer A walks its cat across the arena
- THEN peer B sees A's cat move along the same path with the walk animation playing

#### Scenario: Idle remote cat
- GIVEN peer A stops moving
- WHEN B observes A's cat
- THEN it stops and returns to idle animation

### Requirement: Local-only camera
Each peer MUST have a camera following only its own cat, bound at runtime once that cat spawns. A peer MUST NOT follow or be controlled by another peer's cat.

#### Scenario: Camera follows own cat
- GIVEN two peers in a started game
- WHEN each moves its cat
- THEN each peer's view follows its own cat and never switches to the other's

### Requirement: Despawn on disconnect
When a client disconnects, its cat MUST be removed on all remaining peers. Remaining cats and their sync MUST be unaffected.

#### Scenario: Client quit removes cat
- GIVEN a started game with host and two clients
- WHEN one client quits
- THEN its cat disappears on the host and the other client, with no script errors

### Requirement: Host loss cleans up
When the host disconnects, clients MUST discard all replicated cats and the arena and return to the menu (see network-session).

#### Scenario: Host quits during game
- GIVEN a started game
- WHEN the host quits
- THEN each client's arena is unloaded, no orphan cats remain, and the menu shows the host-left message

### Requirement: Clean runtime
Loading the arena and running the full multi-instance checklist (join, start, move, client quit, host quit, full lobby, late join) MUST produce no script errors or warnings from the new code.

#### Scenario: Load check
- GIVEN the project is opened in Godot 4.8
- WHEN the main scene and arena scene are loaded
- THEN no script or scene errors are reported
