extends GutTest
## Two NetworkManager copies on loopback share the map seed; the level builds from it.

const PORT := 47814
const LEVEL_PATH := "res://scenes/levels/labyrinth.tscn"

var _host: Node
var _client: Node


## Counts level changes instead of replacing the test runner's scene.
class Session extends "res://scripts/net/network_manager.gd":
	var level_changes: int = 0

	func _change_to_level() -> void:
		level_changes += 1

	func _return_to_menu(_message: String) -> void:
		pass


func after_each() -> void:
	# The client leaves first, so it never sees the host disappear.
	for session: Node in [_client, _host]:
		if session == null:
			continue
		session._reset_session()
		var branch := session.get_parent()
		var path := branch.get_path()
		branch.free()
		get_tree().set_multiplayer(null, path)
	_host = null
	_client = null
	NetworkManager._reset_session()


func _session(branch_name: String) -> Session:
	var branch := Node.new()
	branch.name = branch_name
	add_child(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var session := Session.new()
	session.name = "NetworkManager"
	branch.add_child(session)
	return session


## A lobby with an admitted client.
func _lobby() -> void:
	_host = _session("Host")
	_client = _session("Client")
	assert_eq(_host.host(PORT), OK)
	assert_eq(_client.join("127.0.0.1", PORT), OK)
	for attempt in 200:
		if _host.get_player_ids().size() == 2 and _client.state == Session.State.LOBBY:
			break
		await wait_physics_frames(1)
	assert_true(_host.can_start(), "client admitted")


func test_both_peers_load_the_level_once_with_the_hosts_seed() -> void:
	await _lobby()

	_host.start_game()
	await wait_seconds(0.3)

	assert_ne(_host.map_seed, 0)
	assert_eq(_client.map_seed, _host.map_seed)
	assert_eq([_host.level_changes, _client.level_changes], [1, 1])


func test_the_next_game_gets_a_new_seed() -> void:
	await _lobby()
	_host.start_game()
	await wait_seconds(0.3)
	var first: int = _host.map_seed

	_host.state = Session.State.LOBBY
	_host.start_game()
	await wait_seconds(0.3)

	assert_ne(_host.map_seed, first)
	assert_eq(_client.map_seed, _host.map_seed)


func test_a_client_cannot_choose_the_seed() -> void:
	await _lobby()

	_client.start_game()
	_client._load_game.rpc_id(1, 99)
	await wait_seconds(0.3)

	assert_eq(_host.map_seed, 0)
	assert_eq(_host.level_changes, 0)
	assert_engine_error("_load_game")


func test_nothing_spawns_until_every_peer_has_built_its_level() -> void:
	await _lobby()
	watch_signals(_host)
	_host.start_game()
	await wait_seconds(0.3)

	_host._report_ready()
	await wait_seconds(0.3)
	assert_signal_not_emitted(_host, "all_players_ready")

	_client._report_ready()
	await wait_seconds(0.3)
	assert_signal_emitted(_host, "all_players_ready")


func test_games_start_in_the_labyrinth() -> void:
	assert_eq(NetworkManager.LEVEL_SCENE, LEVEL_PATH)


## The level inside a session, as if the host had just started the game.
func _session_level(map_seed: int) -> Labyrinth:
	NetworkManager.state = NetworkManager.State.IN_GAME
	NetworkManager.map_seed = map_seed
	NetworkManager._registry = {1: true}
	var level: Labyrinth = (load(LEVEL_PATH) as PackedScene).instantiate()
	add_child_autofree(level)
	await wait_physics_frames(3)
	for body: Node in get_tree().get_nodes_in_group("cats") + get_tree().get_nodes_in_group("enemies"):
		body.set_physics_process(false)
	return level


func test_the_level_builds_the_map_of_the_session_seed() -> void:
	var level := await _session_level(7)

	assert_eq(level.layout.tiles, MapGenerator.generate(7).tiles)
	assert_eq(level.describe(), "seed 7, checksum %d" % hash(MapGenerator.generate(7).tiles))


func test_the_servers_enemies_spawn_with_a_route_finder() -> void:
	var level := await _session_level(7)

	var enemies := level.get_node("Enemies").get_children()
	assert_eq(enemies.size(), MapGenerator.GENERATORS)
	for enemy: Enemy in enemies:
		assert_not_null(enemy.navigator)
