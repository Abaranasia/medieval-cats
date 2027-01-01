# Delta for network-session

## MODIFIED Requirements

### Requirement: Scope limits
The session SHALL target PC only and MUST NOT implement relay/NAT traversal or dedicated server mode. The host MUST be authoritative for enemies, health and damage. Cat movement MUST remain owner-simulated.
(Previously: all server-authoritative simulation was forbidden.)

#### Scenario: Direct connection only
- GIVEN peers that can reach each other by IP (LAN or VPN)
- WHEN they connect
- THEN no relay or matchmaking service is used

#### Scenario: Client cannot set combat state
- GIVEN a connected client
- WHEN it tries to change health or enemy state directly
- THEN host state is unchanged

#### Scenario: Owner keeps movement
- GIVEN a started game
- WHEN a living cat's owner moves it
- THEN the owner simulates the movement without waiting for the host
