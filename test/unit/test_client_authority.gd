extends GutTest
## A real host and client on loopback, each on its own branch of the test tree:
## a caller that is not the server cannot change health or enemy state.

const ENEMY_SCENE := preload("res://scenes/enemy/enemy.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")
const GENERATOR_SCENE := preload("res://scenes/enemy/enemy_generator.tscn")
const COUNTDOWN_SCENE := preload("res://scenes/ui/respawn_countdown.tscn")
const OBJECTIVE_SCENE := preload("res://scenes/ui/level_objective.tscn")
const PICKUP_SCENE := preload("res://scenes/pickups/healing_pickup.tscn")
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


## Puts a generator on both branches, in the client cat's arc. Returns the host's, then the client's.
func _add_generators() -> Array[Health]:
	var healths: Array[Health] = []
	for branch: Node3D in [_host, _client]:
		var generator: EnemyGenerator = GENERATOR_SCENE.instantiate()
		generator.name = "Generator0"
		generator.position = Vector3(0, 0, 1.2)
		branch.add_child(generator)
		healths.append(generator.health)
	return healths


func test_client_swing_damages_a_generator_on_both_peers() -> void:
	var healths := _add_generators()

	(_client.get_node("Cat") as Cat).try_attack()
	await wait_seconds(0.3)

	assert_eq([healths[0].current, healths[1].current], [125, 125])


func test_client_cannot_damage_or_overwrite_a_generator() -> void:
	var healths := _add_generators()

	healths[1].take_damage(150)
	healths[1]._apply_health.rpc_id(1, 0)
	await wait_seconds(0.3)

	assert_eq([healths[0].current, healths[1].current], [150, 150])
	assert_engine_error("_apply_health")


## The objective and enemy production of a level with two generators, on both branches.
func _add_objective(branch: Node3D) -> void:
	var generators := Node3D.new()
	generators.name = "Generators"
	branch.add_child(generators)
	for i in 2:
		var generator: EnemyGenerator = GENERATOR_SCENE.instantiate()
		generator.name = "Generator%d" % i
		generator.position = Vector3(10 + 5 * i, 0, 0)
		generators.add_child(generator)
	var enemies := Node3D.new()
	enemies.name = "Enemies"
	branch.add_child(enemies)
	var spawner := EnemySpawner.new()
	spawner.name = "EnemySpawner"
	spawner.spawn_points = generators
	spawner.slot_count = 2
	spawner.spawn_path = NodePath("../Enemies")
	branch.add_child(spawner)
	var objective: LevelObjective = OBJECTIVE_SCENE.instantiate()
	objective.name = "LevelObjective"
	objective.generators = generators
	objective.completed.connect(spawner.clear_enemies)
	branch.add_child(objective)


## Counter text, whether victory shows and the number of enemies on `branch`.
func _objective_state(branch: Node3D) -> Array:
	return [
		(branch.get_node("LevelObjective/Counter") as Label).text,
		(branch.get_node("LevelObjective/Victory") as Label).visible,
		branch.get_node("Enemies").get_child_count(),
	]


func test_client_sees_the_same_counter_and_victory_as_the_host() -> void:
	_add_objective(_host)
	_add_objective(_client)
	(_host.get_node("EnemySpawner") as EnemySpawner)._on_all_players_ready()
	await wait_seconds(0.3)
	assert_eq(_objective_state(_client), ["Generators left: 2", false, 2])

	(_host.get_node("Generators/Generator0") as EnemyGenerator).health.take_damage(150)
	await wait_seconds(0.3)
	assert_eq(_objective_state(_client), ["Generators left: 1", false, 2])

	(_host.get_node("Generators/Generator1") as EnemyGenerator).health.take_damage(150)
	await wait_seconds(0.3)

	assert_eq(_objective_state(_host), ["Generators left: 0", true, 0])
	assert_eq(_objective_state(_client), ["Generators left: 0", true, 0])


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
	return await _spawn_cats(_client_id)


## Returns the host's copy, then the client's. Peer 1 is the host.
func _spawn_cats(owner_id: int) -> Array[Cat]:
	for branch: Node3D in [_host, _client]:
		var points := Node3D.new()
		points.add_child(Marker3D.new())
		var rig := CameraRig.new()
		var spawner := PlayerSpawner.new()
		spawner.name = "PlayerSpawner"
		spawner.spawn_points = points
		spawner.camera_rig = rig
		spawner.spawn_path = NodePath("..")
		var countdown: RespawnCountdown = COUNTDOWN_SCENE.instantiate()
		countdown.name = "RespawnCountdown"
		spawner.countdown = countdown
		for node: Node in [points, rig, countdown, spawner]:
			branch.add_child(node)
	(_host.get_node("PlayerSpawner") as PlayerSpawner).spawn(
			{"peer_id": owner_id, "position": Vector3(2, 0, 3), "color_index": 1})
	await wait_seconds(0.3)
	var cats: Array[Cat] = []
	for branch: Node3D in [_host, _client]:
		var cat: Cat = branch.get_node(str(owner_id))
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

	(_client.get_node("PlayerSpawner") as PlayerSpawner)._respawn_cat.rpc_id(1, _client_id, Vector3.ZERO, 1)
	await wait_seconds(0.3)

	assert_eq(cats[0].health.current, 0)
	assert_eq(cats[0].life, 0)
	assert_engine_error("_respawn_cat")


func _spawner(branch: Node3D) -> PlayerSpawner:
	return branch.get_node("PlayerSpawner")


## The owner's physics is off in these tests, so a move is written by hand.
func _place(cat: Cat, at: Vector3) -> void:
	cat.position = at
	cat.sync_position = at


## The owner keeps sending its death position until the respawn reaches it.
func test_position_from_the_previous_life_is_ignored() -> void:
	var cats: Array[Cat] = await _spawn_client_cats()
	var spawn := Vector3(2, 0, 3)
	_spawner(_host).respawn_delay = 60.0 # Keeps the real timer out of the way.
	cats[0].set_physics_process(true) # Remote smoothing on the host.
	_place(cats[1], Vector3(9, 0, 9))
	await wait_seconds(0.3)
	assert_eq(cats[0].sync_position, Vector3(9, 0, 9))

	cats[0].health.take_damage(100)
	_spawner(_host)._respawn_cat(_client_id, spawn, 1) # The client has not heard yet.
	var marker := Vector3(0, 0, 7)
	cats[1].velocity = marker
	await wait_seconds(0.3)

	assert_eq(cats[0].velocity, marker, "a packet from the old life arrived")
	assert_eq(cats[0].sync_position, spawn)
	assert_eq(cats[0].position, spawn)

	_spawner(_client)._respawn_cat(_client_id, spawn, 1)
	_place(cats[1], Vector3(4, 0, 4))
	await wait_seconds(0.3)

	assert_eq(cats[0].sync_position, Vector3(4, 0, 4))
	assert_almost_eq(cats[0].position.x, 4.0, 0.1)


## A new life's position may overtake the reliable respawn RPC.
func test_position_ahead_of_the_respawn_waits_for_it() -> void:
	var cats: Array[Cat] = await _spawn_client_cats()
	var spawn := Vector3(2, 0, 3)
	_spawner(_host).respawn_delay = 60.0
	cats[0].set_physics_process(true)
	_place(cats[1], Vector3(9, 0, 9))
	await wait_seconds(0.3)
	cats[0].health.take_damage(100)
	await wait_seconds(0.2)

	_spawner(_client)._respawn_cat(_client_id, spawn, 1) # The host has not yet.
	_place(cats[1], Vector3(4, 0, 4))
	var marker := Vector3(0, 0, 7)
	cats[1].velocity = marker
	await wait_seconds(0.3)

	assert_eq(cats[0].velocity, marker, "a packet from the new life arrived")
	assert_eq(cats[0].position, Vector3(9, 0, 9))

	_spawner(_host)._respawn_cat(_client_id, spawn, 1)
	await wait_seconds(0.3)

	assert_eq(cats[0].sync_position, Vector3(4, 0, 4))
	assert_almost_eq(cats[0].position.x, 4.0, 0.1)


## Kills the cat three times on the real timer; the other peer must follow every life.
func _assert_remote_follows_through_respawns(owner_id: int) -> void:
	var cats: Array[Cat] = await _spawn_cats(owner_id)
	var owner_index := 0 if owner_id == 1 else 1
	var mine := cats[owner_index]
	var remote := cats[1 - owner_index]
	_spawner(_host).respawn_delay = 0.2
	remote.set_physics_process(true)

	for life: int in [1, 2, 3]:
		_place(mine, Vector3(9, 0, 9))
		await wait_seconds(0.2)
		cats[0].health.take_damage(100)
		await wait_seconds(0.5)
		assert_eq([mine.life, remote.life], [life, life])
		assert_eq(remote.health.current, 100)

		var moved := Vector3(4 + life, 0, 5)
		_place(mine, moved)
		await wait_seconds(0.3)
		assert_eq(remote.sync_position, moved, "life %d" % life)
		assert_almost_eq(remote.position.x, moved.x, 0.1)


func test_client_owned_cat_keeps_syncing_after_repeated_respawns() -> void:
	await _assert_remote_follows_through_respawns(_client_id)


func test_host_owned_cat_keeps_syncing_after_repeated_respawns() -> void:
	await _assert_remote_follows_through_respawns(1)


func test_client_copy_of_a_corpse_matches_and_stands_up() -> void:
	var cats: Array[Cat] = await _spawn_client_cats()
	_spawner(_host).respawn_delay = 60.0

	cats[0].health.take_damage(100)
	await wait_seconds(0.2)

	for cat: Cat in cats:
		assert_almost_eq((cat.get_node("Visual") as Node3D).rotation.z, -PI / 2.0, 0.001)
		assert_eq(cat.collision_layer, 0)
		assert_eq((cat.get_node("HealthLabel") as Label3D).text, "0")

	_spawner(_host)._respawn(_client_id, Vector3(2, 0, 3))
	await wait_seconds(0.3)

	for cat: Cat in cats:
		assert_eq((cat.get_node("Visual") as Node3D).rotation.z, 0.0)
		assert_eq(cat.collision_layer, 2)


## Whether the host's and the client's countdown are showing, in that order.
func _countdowns_shown() -> Array:
	return [_host, _client].map(func(branch: Node3D) -> bool:
		return (branch.get_node("RespawnCountdown") as RespawnCountdown).visible)


func _assert_only_the_owner_sees_the_countdown(owner_id: int) -> void:
	var cats: Array[Cat] = await _spawn_cats(owner_id)
	_spawner(_host).respawn_delay = 60.0

	cats[0].health.take_damage(100)
	await wait_seconds(0.2)

	assert_eq(_countdowns_shown(), [owner_id == 1, owner_id != 1])
	var mine: Node3D = _host if owner_id == 1 else _client
	assert_eq((mine.get_node("RespawnCountdown/Label") as Label).text, "Respawning in 5")

	_spawner(_host)._respawn(owner_id, Vector3(2, 0, 3))
	await wait_seconds(0.3)

	assert_eq(_countdowns_shown(), [false, false])


func test_client_death_shows_only_the_clients_countdown() -> void:
	await _assert_only_the_owner_sees_the_countdown(_client_id)


func test_host_death_shows_only_the_hosts_countdown() -> void:
	await _assert_only_the_owner_sees_the_countdown(1)


## A pickup on both branches. The two copies of the cat stay together, since both are in the
## "cats" group: the host's is first in the tree and wins the tie.
func test_pickup_use_and_return_reach_the_client_which_cannot_drive_it() -> void:
	var pickups: Array[HealingPickup] = []
	var cats: Array[Cat] = []
	for branch: Node3D in [_host, _client]:
		var pickup: HealingPickup = PICKUP_SCENE.instantiate()
		pickup.name = "Pickup0"
		pickup.position = Vector3(5, 0, 5)
		pickup.return_delay = 0.6
		branch.add_child(pickup)
		pickups.append(pickup)
		cats.append(branch.get_node("Cat") as Cat)
	var state := func() -> Array:
		return [cats[0].health.current, cats[1].health.current, pickups[0].visible, pickups[1].visible]
	cats[0].health.take_damage(70)
	await wait_seconds(0.2)

	cats[1].health.heal(40)
	pickups[1]._set_available.rpc_id(1, false)
	await wait_seconds(0.3)

	assert_eq(state.call(), [30, 30, true, true])
	assert_engine_error("_set_available")

	for cat in cats:
		_place(cat, pickups[0].position)
	await wait_seconds(0.3)

	assert_eq(state.call(), [70, 70, false, false])

	for cat in cats:
		_place(cat, Vector3.ZERO)
	await wait_seconds(0.6)

	assert_eq(state.call(), [70, 70, true, true])
