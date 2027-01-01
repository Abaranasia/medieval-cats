## Exploration: combat-foundation

### Current State
- `NetworkManager` autoload owns session, admission, ready barrier. No joining after start, so no late-join combat state.
- `PlayerSpawner` spawns cats server-side; `spawn_function` calls `set_multiplayer_authority(peer_id, true)` (recursive). Cats replicate `sync_position`, `sync_yaw`, `velocity` at 20 Hz (ALWAYS); remotes smooth at rate 15 and snap beyond 3 m.
- No combat, health, enemy, attack input or UI in the arena. `CatVisuals` is procedural.
- `openspec/specs/network-session/spec.md` "Scope limits" says the session MUST NOT implement "server-authoritative simulation". Server-owned enemies/health contradict that wording: a MODIFIED delta is required.
- No test runner. `config.yaml` says no godot binary on PATH, but the last verify report ran `godot --headless` (config note looks outdated).

### Affected Areas
- `scripts/player/cat.gd`, `scenes/player/cat.tscn`: health node, attack, dead state, respawn.
- `scripts/net/player_spawner.gd`: server authority for the health node; respawn.
- `scenes/levels/test_arena.tscn`: enemy container and enemy spawner (hand-written exported Node refs need `node_paths`).
- `project.godot`: `attack` input action.
- New: health, attack, enemy, enemy spawner scripts; enemy scene.
- Specs: new `combat` and `enemy` domains; modify `network-session` scope limits.

### Code constraints design must handle
1. Recursive authority gives any child of a cat to the client. A health node needs `set_multiplayer_authority(1)` after the recursive call, inside `spawn_function` (runs on all peers, before tree entry), with its own synchronizer.
2. `@rpc("authority")` on `Cat` accepts only the owning client, not the server. Server-to-owner messages (respawn) go on a server-owned node.
3. The server cannot move a client's cat; respawn position must be applied by the owner on server request.
4. On the server a remote cat's `position` is smoothed (extra lag of roughly 70 ms). Range checks should use `sync_position`.
5. Enemy bodies on clients are delayed copies; physical cat/enemy collision would block or jitter the owner. Use separate collision layers.
6. The standalone offline arena must keep working; client-to-server RPCs must also work when the caller is peer 1 (`call_local` or direct call; check sender id behaviour).
7. Disconnect while dead: a pending respawn must tolerate a freed cat.

### Approaches: authority for hits and health
Health is server-owned in all options (enemies too).

| Option | Pros | Cons | Effort |
|---|---|---|---|
| A. Server decides hits: client sends attack intent, server checks range/arc in its own state | One truth, simple rules | Client sees enemies late, so visible hits miss | Low |
| B. Client detects, server validates: client sends enemy id; server checks alive, cooldown, range with tolerance | Feels immediate; server still owns damage | Trusts the client somewhat; tolerance needs tuning | Low-Med |
| C. Server rewinds enemy history (lag compensation) | Fair and accurate | History buffer, timestamps, clock sync; far beyond a slice | High |

Latency estimate for A (not measured): at 100 ms RTT, what a client sees is about 150-200 ms behind the server when its request arrives (RTT, send interval, smoothing); at 3 m/s that is about 0.5 m.

Enemy hitting a cat:

| Option | Pros | Cons |
|---|---|---|
| Server decides at end of a telegraphed windup | Consistent, cheap | Late dodges can still be hit; window shrinks by about RTT |
| Victim's client decides and reports | What you see is what hits you | Client can ignore damage; second authority path |

### Approaches: enemy ownership and sync
| Option | Pros | Cons | Effort |
|---|---|---|---|
| Server-owned, second `MultiplayerSpawner` + synchronizer, same smoothing pattern as cats | Reuses proven pattern; one AI brain | Listen-server host has zero latency | Low-Med |
| Enemy owned by nearest player | Responsive for that player | Authority handoff, disconnect cases | High |
| Each peer simulates enemies | No bandwidth | Diverges | Not viable |

### Death and respawn
| Option | Pros | Cons |
|---|---|---|
| Timed respawn at spawn point | Smallest, proves the path | No stakes |
| Downed, ally revives | Co-op identity | Revive interaction, all-down rule, more UI |
| Dead until encounter ends | Real stakes | Needs encounter and reset logic |

### Recommendation
Smallest slice: one enemy type (chase nearest living cat, telegraphed melee), one cat melee swing, server-owned HP for both, attacker-side detection with server validation (B), server-decided enemy hits with a windup of about 0.5 s, timed respawn for cats and enemies, minimal feedback (swing, hit flash, windup tint, HP `Label3D`). No loot, XP, ranged, HUD, knockback or navigation mesh (the arena is open; pillars may snag a straight chase).

### Test runner
Keep it out of this change; do it first as a small tooling change, then apply Strict TDD to combat. Vendored addon code would swamp the 800-line budget. Compatibility with 4.8 is unconfirmed: GUT 9.7.1 lists 4.7.x (github.com/bitwes/Gut), and no gdUnit4 release claiming 4.8 was found. A short spike must confirm one runs headless on 4.8. Unit tests can cover damage, cooldown, validation and death; replication and latency still need the multi-process probe (consider committing it) plus a latency tool such as clumsy or a real VPN.

### Size estimate (game code and scenes, additions + deletions)
| Item | Lines |
|---|---|
| Health node | 50-70 |
| Cat attack and validation | 80-110 |
| Cat death/respawn, spawner changes, cat.tscn | 80-100 |
| Enemy script and scene | 170-220 |
| Enemy spawner, arena, input action | 70-100 |
| Feedback visuals | 60-100 |
| Total | 510-700 |

Fits 800 for code only. SDD artifacts and tests in the same PR would very likely exceed it; decide whether they count, or split (cat attack + enemy + health first, death/respawn second).

### Risks
- Spec conflict on server-authoritative simulation.
- Authority mistakes on nodes under client-owned cats fail at runtime only.
- Feel under latency cannot be judged on localhost; the only two-machine check predates the spawner fix.
- Open follow-ups from multiplayer-foundation (pending-slot hogging, misleading kick message) are unrelated and should stay out.

### Product questions for the owner
1. Combat feel: deliberate, telegraphed (souls-like) or fast and hack-and-slash?
2. First cat attack: melee claw/weapon or ranged?
3. Aim: facing direction, mouse cursor, or soft auto-target?
4. Is there a dodge or block in the first slice?
5. When a cat dies: timed respawn, ally revive, or out until the encounter or run ends? What if all die?
6. Should fairness favor what the player sees (some cheating possible among friends) or strict host truth?
7. Friendly fire?
8. First enemy: what is it (rat, skeleton, other) and should the slice have one or a few?
9. Do cats have distinct roles, or identical kits for now?
10. Should enemy health scale with player count?

### Ready for Proposal
Yes, after the owner answers at least 1-3, 5 and 6, and decides the test-runner ordering.
