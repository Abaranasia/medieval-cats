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

## Tests

Unit tests live in `test/unit/` and use [GUT](https://github.com/bitwes/Gut) 9.7.1 (MIT),
vendored in `addons/gut/`. Run them from a Bash shell (Git Bash on Windows):

```bash
GODOT="<path to the Godot 4.8 console executable>" bash tools/run_tests.sh
```

`GODOT` defaults to `godot`. The script imports the project first, then exits nonzero on
failed tests, parse errors, ignored test scripts or when no test ran. `TEST_TIMEOUT`
(seconds, default `300`) bounds the test run where the `timeout` command exists.

Godot 4.8 adds settings to some `addons/gut/**/*.import` files on import. Do not include
those edits in unrelated commits; `git restore addons/gut` discards them.
