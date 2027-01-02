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
		(cat.get_node("Health") as Health).set_multiplayer_authority(1)
		(cat.get_node("Health") as Health).setup(100)
		branch.add_child(cat)
		cat.set_physics_process(false)


func after_each() -> void:
	for branch: Node3D in [_client, _host]:
		var path := branch.get_path()
		var peer := branch.multiplayer.multiplayer_peer
		branch.free() # Before closing: replicated nodes still send on the way out.
		peer.close()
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


func test_client_sees_the_windup_tint() -> void:
	(_host.get_node("Enemy") as Enemy).sync_windup = true
	await wait_seconds(0.3)

	var body: MeshInstance3D = _client.get_node("Enemy/Body")
	assert_eq((body.material_override as StandardMaterial3D).albedo_color, Enemy.WINDUP_COLOR)


## Real spawn through a PlayerSpawner on both branches; the client owns the cat.
func _spawn_client_cats() -> Array[Cat]:
	for branch: Node3D in [_host, _client]:
		var points := Node3D.new()
		points.add_child(Marker3D.new())
		var rig := CameraRig.new()
		var spawner := PlayerSpawner.new()
		spawner.name = "PlayerSpawner"
		spawner.spawn_points = points
		spawner.camera_rig = rig
		spawner.spawn_path = NodePath("..")
		for node: Node in [points, rig, spawner]:
			branch.add_child(node)
	(_host.get_node("PlayerSpawner") as PlayerSpawner).spawn(
			{"peer_id": _client_id, "position": Vector3(2, 0, 3), "color_index": 1})
	await wait_seconds(0.3)
	var cats: Array[Cat] = []
	for branch: Node3D in [_host, _client]:
		var cat: Cat = branch.get_node(str(_client_id))
		cat.set_physics_process(false)
		cats.append(cat)
	return cats


func test_cat_death_and_respawn_reach_the_client() -> void:
	var cats: Array[Cat] = await _spawn_client_cats()
	(_host.get_node("PlayerSpawner") as PlayerSpawner).respawn_delay = 0.4
	cats[1].position = Vector3(9, 0, 9)

	cats[0].health.take_damage(100)
	await wait_seconds(0.2)
	assert_eq(cats[1].health.current, 0)
	await wait_seconds(0.5)

	assert_eq(cats[1].health.current, 100)
	assert_almost_eq(cats[1].position.x, 2.0, 0.01)
	assert_almost_eq(cats[1].sync_position.z, 3.0, 0.01)


func test_client_cannot_respawn_its_own_cat() -> void:
	var cats: Array[Cat] = await _spawn_client_cats()
	cats[0].health.take_damage(100)
	await wait_seconds(0.2)

	(_client.get_node("PlayerSpawner") as PlayerSpawner)._respawn_cat.rpc_id(1, _client_id, Vector3.ZERO)
	await wait_seconds(0.3)

	assert_eq(cats[0].health.current, 0)
	assert_engine_error("_respawn_cat")
