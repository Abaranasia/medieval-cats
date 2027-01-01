# Medieval Cats

Isometric 3D co-op prototype built with Godot 4.8 (GDScript).

## Multiplayer (direct connection, up to 6 players)

Connections are direct (ENet over UDP). There is no relay or dedicated server.

1. The host starts the game and clicks **Host** (default port `7777`).
2. Other players enter the host's IP address and port, then click **Join**.
3. When everyone is in the lobby, the host clicks **Start**. Players cannot join after the game starts.

### Playing over the internet

Direct connections do not work across most home routers. Use a virtual LAN such as
Tailscale, ZeroTier or Radmin VPN: every player joins the same VPN network, and clients
enter the host's VPN IP address.

### Firewall

The host must allow incoming UDP traffic on the chosen port (default `7777`). On Windows,
allow Godot (or the exported game) through the firewall when the prompt appears, or add an
inbound UDP rule for the port.
