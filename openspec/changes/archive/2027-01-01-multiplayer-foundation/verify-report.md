```yaml
schema: gentle-ai.verify-result/v1
evidence_revision: sha256:cb9f1ff3dd5db36055597f4bab01ab233fd1917c377435e4c7a31c2700a8701d
verdict: pass_with_warnings
blockers: 0
critical_findings: 0
requirements: 20/20
scenarios: 28/28
test_command: bash "$TEMP/claude/s/164432760776/scratchpad/mfprobe/run.sh"
test_exit_code: 0
test_output_hash: sha256:e5791f713d948103c80f34eb17d23faf627d7bdae70929a142652e692de8491c
build_command: godot --headless --path . --import
build_exit_code: 0
build_output_hash: sha256:3e0e896ef4325705951eb3361cf412c2b6d83e728fae60a0d2f557daf13956bd
```

## Verification Report

**Change**: multiplayer-foundation
**Version**: N/A (delta specs)
**Mode**: Standard. Strict TDD was requested for the session but cannot apply (see Testing capabilities).
**Verdict**: PASS WITH WARNINGS (0 CRITICAL, 2 WARNING, 6 SUGGESTION)
**Verified tree**: commit fc647047, tree 56e5a668 (before this report was rewritten).

### Testing capabilities
Source: `sdd-init/medieval-cats` and `openspec/config.yaml`. There is no automated test runner (no GUT or gdUnit4), no linter, formatter or coverage tool, and `strict_tdd: false` is recorded because it cannot be enforced. The apply phase recorded no TDD evidence, and none is claimed. Project config and design rely on manual and runtime verification.

The `test_command` above is **not** a project test suite. It is a temporary headless multi-process probe written for this verification, kept outside the repository (the scratchpad copy can be cleared; sources are in the appendix). It assists the manual record and does not replace a runner.

### Completeness
| Metric | Value |
|--------|-------|
| Tasks total | 19 |
| Tasks complete | 19 |
| Tasks incomplete | 0 |

### Build and runtime execution (2027-01-01, this verification)
**Import check**: exit 0, no error or warning lines in the output.

**Headless probe**: exit 0. Nine processes on 127.0.0.1 (one solo, host plus five clients, one seventh client, one late client), all assertions passed. It covered: menu launch; invalid address and port; port in use; connect timeout; solo start; six-peer lobby; seventh peer rejected; client start ignored; six cats on six distinct spawn points with matching authority on every peer; camera bound to the own cat; no UI in the arena; one client's input moving only its own cat, seen remotely, then settling; client quit removing its cat; host quit returning clients to the menu with the message; hosting again; late join rejected. The only engine `ERROR` line ("Couldn't create an ENet host.") is provoked on purpose by the port-in-use case.

The probe did not cover: two machines, lobby-stage client leave, lobby-stage host quit, client quit while loading, the ready timeout, rendering or visual smoothness.

**Coverage**: not available.

### Recorded evidence from earlier verification
Initial evidence (reported to the earlier verifier, not run by it): Godot MCP load of menu and arena with 0 errors and warnings (4.8). User: host+1 and host+2 clients on 127.0.0.1, cats spawn, each client controls its own cat, movement syncs (verifies spike 2.4).

#### Manual runtime checks (2026-12-24, user, local instances)
Passed: ready timeout (stalled client disconnected after 20 s), host quit in game, client quit in game, late join, port in use, connect timeout, 6-player cap, leave and rejoin from lobby. Spike 1.2 is confirmed: both FULL and STARTED reasons reach the client. That report also marked camera follow and spawning as passing, which was wrong (see below).

#### Manual runtime checks (2027-01-01, user)
- Two-PC test with an exported Windows build (V6): passed. **This ran before the fix in fc64704; that build still had the defect below.**
- Standalone arena, invalid address/port, host starts alone, client cannot start, host quit in lobby, six cats spawned, client quit while loading: passed. The record states that the standalone arena check ran after the fix; it does not state this for the others.

#### Defect found and fixed (2027-01-01, fc64704)
The camera did not follow the cat. `test_arena.tscn` lacked `node_paths` on `PlayerSpawner`, so `camera_rig` and `spawn_points` were null with no error: no camera follow, and every cat spawned at the origin. Fixed, confirmed by a headless probe and by the user. The probe in this verification confirms both behaviors again on fc64704 with six peers.

### Spec Compliance Matrix
Evidence: P = this verification's headless probe, U = user-verified (recorded), S = static inspection.

| Requirement | Scenario | Evidence | Result |
|---|---|---|---|
| Host a session | Host succeeds | P, U, S | COMPLIANT |
| Host a session | Port in use | P, U, S | COMPLIANT |
| Join by IP and port | Join succeeds | P, U, S | COMPLIANT |
| Join by IP and port | Invalid address | P, U, S | COMPLIANT |
| Join by IP and port | Unreachable host or timeout | P, U, S | COMPLIANT |
| Player cap | Seventh peer rejected | P, U, S | COMPLIANT |
| Peer registry and signals | Registry tracks peers | P (host registry), U, S | COMPLIANT |
| Client disconnect | Client quits mid-game | P, U, S | COMPLIANT |
| Host disconnect ends session | Host quits in lobby or game | P (game), U (lobby and game), S | COMPLIANT |
| Lobby-only joining | Join during game | P, U, S | COMPLIANT |
| Scope limits | Direct connection only | U (two machines, pre-fix), S (no relay code) | COMPLIANT |
| Main menu | Launch | P, U, S | COMPLIANT |
| Player list | Join updates everyone | P, U, S | COMPLIANT |
| Player list | Leave updates everyone | U, S | COMPLIANT |
| Host-only Start | Host starts alone | P, U, S | COMPLIANT |
| Host-only Start | Host starts with clients | P, U, S | COMPLIANT |
| Host-only Start | Client cannot start | P, U, S | COMPLIANT |
| Lobby closes on Start | Game in progress | P (no Control nodes in arena), U (task V3 ticked), S | COMPLIANT |
| Error and notice display | Message after host loss | P, U, S | COMPLIANT |
| One cat per peer | Cats spawned on start | P (six peers), U, S | COMPLIANT |
| One cat per peer | Six players | P, U, S | COMPLIANT |
| Owner authority | Input affects only own cat | P, U, S | COMPLIANT |
| Movement sync | Remote movement visible | P (position and velocity), U, S | COMPLIANT |
| Movement sync | Idle remote cat | P (settles), U, S | COMPLIANT |
| Local-only camera | Camera follows own cat | P (target binding), U (after fix), S | COMPLIANT |
| Despawn on disconnect | Client quit removes cat | P, U, S | COMPLIANT |
| Host loss cleans up | Host quits during game | P, U, S | COMPLIANT |
| Clean runtime | Load check | P, U, S | COMPLIANT |

**Compliance summary**: 28/28 scenarios, 20/20 requirements. Compliance rests on runtime probe and manual evidence, not on automated project tests.

### Coherence (Design)
| Item | Followed | Notes |
|---|---|---|
| G1 sorted-index spawn | Yes | |
| G2 `start_game` server guard | Yes | |
| G3 list rebuilt from registry | Yes | |
| G4 offline self-spawn | Yes | Deferred `report_level_ready` |
| Replication config, authority, spawn function, deferred peer swaps | Yes | SceneReplicationConfig mode 1=ALWAYS, spawn=false; authority set before enter-tree; spawn_function set before ready report |
| Deviations | Benign | Leave button added, deferred level-ready, per-frame Start refresh in `_process` |

### Issues Found
**CRITICAL**: None

**WARNING** (open, from full-branch review lineage review-c2624f0a4ebe3597, approved; neither reproduced at runtime):
1. R1-001 (risk), `scripts/net/network_manager.gd` admission: unauthenticated peers hold pending slots for up to the 8 s auth timeout and can repeat this, which disables the host's Start and can make legitimate joiners receive "Session is full".
2. R4-001 (resilience), ready timeout: a client kicked for missing the 20 s ready timeout sees "Host disconnected." although the host is still running, and cannot rejoin that game.

**SUGGESTION**
1. IPv6 literals are rejected by the hostname pattern (spec says IP/hostname; acceptable for scope).
2. Start refresh polling in `_process` could be a signal (pending changes); fine for now.
3. No Cancel button while CONNECTING (up to 8 s).
4. README is extra against the design file table but matches task 5.1; fine.
5. Comments in `network_manager.gd` and notes in `tasks.md` still call spikes 1.2 and 2.4 unverified, although both are now verified.
6. No test runner: add GUT or gdUnit4 so these scenarios become repeatable tests.

### Verdict
PASS WITH WARNINGS. All tasks are complete and every scenario has runtime or recorded manual evidence; two review warnings stay open, and the two-machine check predates fc64704.

### Appendix: evidence preimage and probe sources
`evidence_revision` is the SHA-256 of these lines (each newline-terminated):

```text
head=fc647047b629a94a5e16b8011e32809f77836b0a
tree=56e5a668cdc78ffeee0d589547846f33685ef9a8
test_output=sha256:e5791f713d948103c80f34eb17d23faf627d7bdae70929a142652e692de8491c
build_output=sha256:3e0e896ef4325705951eb3361cf412c2b6d83e728fae60a0d2f557daf13956bd
```

`run.sh` (run from the project root):

```bash
#!/usr/bin/env bash
# Temporary multi-process headless probe. Run from the project root.
G="${GODOT:-godot}"
D="$(cd "$(dirname "$0")" && pwd -W 2>/dev/null || pwd)"
run() { timeout 90 "$G" --headless --path . -s "$D/probe.gd" -- "$1" "$2" >"$D/$3.log" 2>&1; echo "exit=$?" >>"$D/$3.log"; }
rm -f "$D"/*.log
run solo 47810 solo
P=47840
run host $P host & sleep 2
run mover $P mover &
run quitter $P quitter &
run observer $P obs1 &
run observer $P obs2 &
run observer $P obs3 &
sleep 2.5
run full $P full &
sleep 10
run late $P late &
wait
rc=0
for n in solo host mover quitter obs1 obs2 obs3 full late; do
  echo "== $n"
  grep -E "PASS|FAIL|done fails|ERROR|WARNING|exit=" "$D/$n.log"
  grep -q "^exit=0" "$D/$n.log" && grep -q "done fails=0" "$D/$n.log" || rc=1
done
exit $rc
```

`probe.gd`:

```gdscript
extends SceneTree
# Temporary verification probe. Args after "--": role port
var nm: Node
var role := ""
var port := 0
var fails := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[0]
	port = a[1].to_int()
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	print("[%s] %s %s" % [role, "PASS" if ok else "FAIL", what])
	if not ok:
		fails += 1

func wait(sec: float) -> void:
	await create_timer(sec).timeout

func until(cond: Callable, sec := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func cats() -> Array:
	if current_scene == null or current_scene.get_node_or_null("Players") == null:
		return []
	return current_scene.get_node("Players").get_children()

func in_menu() -> bool:
	return current_scene != null and current_scene.scene_file_path.ends_with("main_menu.tscn")

func label() -> String:
	return current_scene.get_node("%MessageLabel").text if in_menu() else ""

func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func finish() -> void:
	print("[%s] done fails=%d" % [role, fails])
	quit(1 if fails > 0 else 0)

func _run() -> void:
	await process_frame
	nm = root.get_node("NetworkManager")
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await until(in_menu)
	await wait(0.2)
	match role:
		"solo": await solo()
		"host": await host()
		"full", "late": await rejected()
		_: await client()
	finish()

func solo() -> void:
	check(current_scene.get_node("%HostButton").visible and current_scene.get_node("%JoinButton").visible, "launch: menu shows Host and Join")
	check(nm.join("999.1.1.1", port) == ERR_INVALID_PARAMETER and nm.join("127.0.0.1", 70000) == ERR_INVALID_PARAMETER and nm.state == 0, "invalid address/port rejected before connecting")
	var blocker := ENetMultiplayerPeer.new()
	blocker.create_server(port, 2)
	current_scene.get_node("%PortEdit").text = str(port)
	current_scene.get_node("%HostButton").pressed.emit()
	check(nm.state == 0 and in_menu() and label().begins_with("Could not host"), "port in use: error shown, stays on menu (%s)" % label())
	blocker.close()
	var failed := []
	nm.connection_failed.connect(func(m): failed.append(m))
	nm.join("127.0.0.1", port + 7)
	await until(func(): return not failed.is_empty(), 12.0)
	check(not failed.is_empty() and nm.state == 0 and nm._registry.is_empty() and in_menu(), "unreachable: bounded abort, clean state %s" % str(failed))
	check(nm.host(port) == OK and nm.get_player_ids() == [1], "host succeeds, peer 1 registered")
	await wait(0.2)
	nm.start_game()
	check(await until(func(): return cats().size() == 1), "host starts alone: one cat")

func rejected() -> void:
	var failed := []
	nm.connection_failed.connect(func(m): failed.append(m))
	nm.join("127.0.0.1", port)
	await until(func(): return not failed.is_empty(), 12.0)
	var want := "Session is full." if role == "full" else "Game already started."
	await wait(0.3)
	check(failed == [want] and label() == want and nm.state == 0 and in_menu(), "rejected with '%s' on menu" % label())

func host() -> void:
	check(nm.host(port) == OK, "host")
	check(await until(func(): return nm.get_player_ids().size() == 6, 30.0), "six peers registered")
	await wait(5.0) # Seventh client and client-start attempts happen here.
	check(nm.get_player_ids().size() == 6 and nm.state == 2, "cap holds, client start ignored, still in lobby")
	check(current_scene.get_node("%PlayerList").item_count == 6, "list has 6 entries")
	nm.start_game()
	await arena()
	await wait(10.0)
	check(cats().size() == 5 and nm.get_player_ids().size() == 5, "client quit: cat and registry entry removed")
	await wait(3.0)
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

func client() -> void:
	check(nm.join("127.0.0.1", port) == OK, "join call")
	check(await until(func(): return nm.state == 2), "entered lobby")
	check(await until(func(): return current_scene.get_node("%PlayerList").item_count == 6, 30.0), "list shows 6 entries")
	check(not current_scene.get_node("%StartButton").visible and current_scene.get_node("%WaitingLabel").visible, "Start hidden, waiting label shown")
	if role == "lobbyhostquit":
		return
	nm.start_game()
	await wait(0.5)
	check(nm.state == 2, "client start_game ignored")
	await arena()
	if role == "quitter":
		await wait(8.0)
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		return
	check(await until(func(): return cats().size() == 5, 20.0), "client quit removes its cat")
	check(await until(func(): return in_menu(), 20.0), "host quit: back on menu")
	await wait(0.3)
	check(label() == "Host disconnected." and nm.state == 0 and nm._registry.is_empty() and cats().is_empty(), "host quit: message '%s', clean state, no cats" % label())
	if role == "mover":
		check(nm.host(port + 20) == OK, "can host again without restart")

func arena() -> void:
	check(await until(func(): return cats().size() == 6, 30.0), "six cats in arena")
	await wait(0.5)
	var markers := current_scene.get_node("SpawnPoints").get_children().map(func(m): return flat(m.position))
	var used := {}
	for c in cats():
		for i in markers.size():
			if flat(c.position).distance_to(markers[i]) < 0.2:
				used[i] = true
		check(c.get_multiplayer_authority() == str(c.name).to_int(), "authority matches peer id")
	check(used.size() == 6, "six cats on six distinct spawn points (%d)" % used.size())
	var own: Node = current_scene.get_node("Players").get_node(str(root.multiplayer.get_unique_id()))
	var rig := current_scene.get_node("CameraRig")
	check(rig.target == own, "camera target is own cat")
	var controls := current_scene.find_children("*", "Control", true, false)
	check(controls.is_empty(), "arena has no UI back to lobby")
	# The peer named "mover" walks; everyone observes which cat moved.
	var start := {}
	for c in cats():
		start[c] = flat(c.position)
	if role == "mover":
		await wait(1.0)
		Input.action_press("move_right")
		await wait(0.7)
		Input.action_release("move_right")
		check(flat(own.position).distance_to(start[own]) > 1.0, "own input moves own cat")
		await wait(1.0)
		var others := cats().filter(func(c): return c != own and flat(c.position).distance_to(start[c]) > 0.2)
		check(others.is_empty(), "own input moves no other cat")
	else:
		var moved := func(): return cats().filter(func(c): return flat(c.position).distance_to(start[c]) > 1.0)
		var saw_velocity := await until(func(): return cats().any(func(c): return c != own and c.velocity.length() > 1.0), 8.0)
		check(saw_velocity, "remote velocity replicated while walking")
		await wait(2.0)
		var m: Array = moved.call()
		check(m.size() == 1 and m[0] != own, "exactly one remote cat moved (%d)" % m.size())
		check(m.size() == 1 and flat(m[0].velocity).length() < 0.05 and flat(m[0].position).distance_to(flat(m[0].sync_position)) < 0.05, "remote cat stops and settles")
		check(rig.target == own, "camera stays on own cat")
```
