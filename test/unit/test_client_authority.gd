extends GutTest
## A real host and client on loopback, each on its own branch of the test tree:
## a caller that is not the server cannot change health or enemy state.

const ENEMY_SCENE := preload("res://scenes/enemy/enemy.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")
const PORT := 47813

var _host: Node3D
var _client: Node3D
var _client_id: int


func before_each() -> void:
	var server_peer := ENetMultiplayerPeer.new()
	assert_eq(server_peer.create_server(PORT, 1), OK)
	var client_peer := ENetMultiplayerPeer.new()
	assert_eq(client_peer.create_client("127.0.0.1", PORT), OK)
	_host = _branch("Host", server_peer)
	_client = _branch("Client", client_peer)
	for attempt in 100:
		if _host.multiplayer.get_peers().size() == 1 and _client.multiplayer.get_peers().size() == 1:
			break
		await wait_physics_frames(1)
	_client_id = _client.multiplayer.get_unique_id()
	for branch: Node3D in [_host, _client]:
		var enemy: Enemy = ENEMY_SCENE.instantiate()
		enemy.name = "Enemy"
		enemy.position = Vector3(0, 0, 1)
		(enemy.get_node("Health") as Health).setup(75)
		branch.add_child(enemy)
		enemy.set_physics_process(false)
		var cat: Cat = CAT_SCENE.instantiate()
		cat.name = "Cat"
		cat.set_multiplayer_authority(_client_id)
		branch.add_child(cat)
		cat.set_physics_process(false)


func after_each() -> void:
	for branch: Node3D in [_client, _host]:
		var path := branch.get_path()
		branch.multiplayer.multiplayer_peer.close()
		branch.free()
		get_tree().set_multiplayer(null, path)


func _branch(branch_name: String, peer: MultiplayerPeer) -> Node3D:
	var branch := Node3D.new()
	branch.name = branch_name
	add_child(branch)
	var api := SceneMultiplayer.new()
	get_tree().set_multiplayer(api, branch.get_path())
	api.multiplayer_peer = peer
	return branch


func _health(branch: Node3D) -> Health:
	return branch.get_node("Enemy/Health")


## Positive control: the link works, so the rejections below are not vacuous.
func test_client_swing_is_resolved_by_the_host_and_replicated() -> void:
	(_client.get_node("Cat") as Cat).try_attack()
	await wait_seconds(0.3)

	assert_eq(_health(_host).current, 50)
	assert_eq(_health(_client).current, 50)


func test_client_cannot_damage_or_overwrite_health() -> void:
	_health(_client).take_damage(75)
	assert_eq(_health(_client).current, 75)

	_health(_client)._apply_health.rpc_id(1, 0)
	await wait_seconds(0.3)

	assert_eq(_health(_host).current, 75)
	assert_engine_error("_apply_health")


func test_client_spawns_no_enemies() -> void:
	var spawner := EnemySpawner.new()
	spawner.spawn_points = _client
	spawner.spawn_path = NodePath("..")
	_client.add_child(spawner)
	var before := _client.get_child_count()

	spawner._on_all_players_ready()

	assert_eq(_client.get_child_count(), before)


func test_client_enemy_follows_the_host_and_never_simulates() -> void:
	var enemy: Enemy = _client.get_node("Enemy")
	(_host.get_node("Enemy") as Enemy).sync_position = Vector3(8, 0, 0)
	enemy.set_physics_process(true)
	await wait_seconds(0.3)
	assert_almost_eq(enemy.position.x, 8.0, 0.1)

	# After a disconnect the offline peer claims to be the server.
	enemy.multiplayer.multiplayer_peer.close()
	enemy.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	await wait_physics_frames(5)

	assert_almost_eq(enemy.position.x, 8.0, 0.1)
	assert_almost_eq(enemy.position.z, 0.0, 0.1)
