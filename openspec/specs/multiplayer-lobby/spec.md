# Delta Spec: multiplayer-lobby (new)

Minimal pre-game UI: main menu, lobby, host-only start. No names, colors, or in-game return to lobby.

## Requirements

### Requirement: Main menu
The game MUST start on a main menu offering Host and Join, with IP and port inputs for Join. The menu MUST be the project's main scene and MUST be able to display error and info messages.

#### Scenario: Launch
- GIVEN the game is launched
- WHEN the main scene loads
- THEN the menu is shown with Host and Join options and no script errors

### Requirement: Player list
The lobby MUST show all connected players (one entry per peer, identified by peer id or ordinal) and MUST keep the list identical on every peer as players join or leave.

#### Scenario: Join updates everyone
- GIVEN a lobby with the host and one client
- WHEN a second client joins
- THEN all three peers display three entries

#### Scenario: Leave updates everyone
- GIVEN a lobby with three players
- WHEN one client leaves
- THEN the remaining two peers display two entries

### Requirement: Host-only Start
Only the host MUST be able to start the game. Clients SHALL see Start disabled or hidden and a waiting indicator. The host MAY start with no other players. A start request from a non-host peer MUST be ignored.

#### Scenario: Host starts alone
- GIVEN the host alone in the lobby
- WHEN the host presses Start
- THEN the arena loads with one cat

#### Scenario: Host starts with clients
- GIVEN a lobby with host and two clients
- WHEN the host presses Start
- THEN all three peers load the arena together

#### Scenario: Client cannot start
- GIVEN a client in the lobby
- WHEN the client attempts to trigger Start
- THEN nothing happens and the lobby stays open

### Requirement: Lobby closes on Start
After Start the lobby MUST stop accepting joins (see network-session: lobby-only joining) and the game MUST NOT offer a return to the lobby. Leaving the game means quitting, which for the host ends the session.

#### Scenario: Game in progress
- GIVEN a started game
- WHEN any player looks for a way back to the lobby
- THEN none exists; the only exit is quitting the application

### Requirement: Error and notice display
Failed host/join attempts, full session, game already started, and host disconnect MUST each surface a visible message on the menu.

#### Scenario: Message after host loss
- GIVEN a client was in a lobby or game
- WHEN the host disconnects
- THEN the menu displays a message stating the host left
