# Delta Spec: network-session (new)

Hosting, joining, player cap, failures, and disconnects over ENet (listen server). Transport lives behind the `NetworkManager` autoload.

## Requirements

### Requirement: Host a session
The system MUST let a player host a listen-server session on a configurable port (default 7777) and MUST register the host as peer 1 in the peer registry. The host SHALL also be a player.

#### Scenario: Host succeeds
- GIVEN the main menu with no active session
- WHEN the player chooses Host with port 7777
- THEN a session is created, the host is in the peer registry, and the lobby is shown

#### Scenario: Port in use
- GIVEN another process already listens on the chosen port
- WHEN the player chooses Host
- THEN no session is created, an error message is shown, and the player remains on the menu

### Requirement: Join by IP and port
The system MUST let a player join by entering an IP address and port. The port SHOULD default to 7777. Input that is not a valid IP/hostname or port (1-65535) MUST be rejected before connecting, with an error message.

#### Scenario: Join succeeds
- GIVEN a host in the lobby and a client on the menu
- WHEN the client joins with the host's IP and port
- THEN the client enters the lobby and appears in every peer's player list

#### Scenario: Invalid address
- GIVEN the client is on the menu
- WHEN it submits a malformed IP or an out-of-range port
- THEN no connection attempt is made and an error message is shown

#### Scenario: Unreachable host or timeout
- GIVEN no host answers at the given address
- WHEN the client attempts to join
- THEN after a bounded timeout the attempt is aborted, an error is shown, and the client is on the menu with no leftover session state

### Requirement: Player cap
The session MUST accept at most 6 peers including the host. The cap MUST be a single configurable constant.

#### Scenario: Seventh peer rejected
- GIVEN a lobby with 6 connected peers
- WHEN a seventh client tries to join
- THEN the connection is refused, the client sees a "session full" error and returns to the menu, and the existing 6 peers are unaffected

### Requirement: Peer registry and signals
`NetworkManager` MUST maintain the registry of connected peer ids and MUST emit signals for peer connected, peer disconnected, connection failed, and session ended, so other systems need not touch the transport directly.

#### Scenario: Registry tracks peers
- GIVEN a session with host and two clients
- WHEN one client disconnects
- THEN the registry on all remaining peers contains exactly the host and the other client

### Requirement: Client disconnect
When a client leaves (quit, crash, or network loss) the session MUST continue for the remaining peers and MUST remove that peer from the registry.

#### Scenario: Client quits mid-game
- GIVEN a started game with host and two clients
- WHEN one client closes its game
- THEN the others remain in the game and the peer registry no longer lists that client

### Requirement: Host disconnect ends session
If the host leaves for any reason, the session MUST end for everyone. Each client MUST be returned to the main menu with a message that the host left, and MUST have all session state cleaned up.

#### Scenario: Host quits in lobby or game
- GIVEN clients connected to a host (lobby or started game)
- WHEN the host quits or disconnects
- THEN each client sees the main menu with a "host disconnected" message and can host or join again without restarting

### Requirement: Lobby-only joining
The session MUST reject join attempts once the host has started the game.

#### Scenario: Join during game
- GIVEN a started game
- WHEN a new client attempts to join
- THEN it is rejected, sees a "game already started" error, and returns to the menu; the running game is unaffected

### Requirement: Scope limits
The session SHALL target PC only and MUST NOT implement relay/NAT traversal, dedicated server mode, or server-authoritative simulation.

#### Scenario: Direct connection only
- GIVEN peers that can reach each other by IP (LAN or VPN)
- WHEN they connect
- THEN no relay or matchmaking service is used
