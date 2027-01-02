extends GutTest
## Characterizes PlayerSpawner spawn positions and the arena's node wiring.

const ARENA_SCENE := preload("res://scenes/levels/test_arena.tscn")
const COUNTDOWN_SCENE := preload("res://scenes/ui/respawn_countdown.tscn")


func test_spawn_position_is_zero_without_spawn_points() -> void:
	var spawner: PlayerSpawner = autofree(PlayerSpawner.new())

	assert_eq(spawner._spawn_position(0), Vector3.ZERO)

	spawner.spawn_points = autofree(Node3D.new())
	assert_eq(spawner._spawn_position(0), Vector3.ZERO)


func test_spawn_position_follows_marker_order_and_wraps() -> void:
	var spawner: PlayerSpawner = autofree(PlayerSpawner.new())
	var points: Node3D = autofree(Node3D.new())
	for position: Vector3 in [Vector3(1, 0, 2), Vector3(3, 0, 4)]:
		var marker := Marker3D.new()
		marker.position = position
		points.add_child(marker)
	spawner.spawn_points = points

	assert_eq(spawner._spawn_position(0), Vector3(1, 0, 2))
	assert_eq(spawner._spawn_position(1), Vector3(3, 0, 4))
	assert_eq(spawner._spawn_position(2), Vector3(1, 0, 2))


func test_arena_wires_spawner_to_spawn_points_and_camera_rig() -> void:
	# Instantiated outside the tree, so no _ready() runs and nothing spawns.
	var arena: Node = autofree(ARENA_SCENE.instantiate())
	var spawner: PlayerSpawner = arena.get_node("PlayerSpawner")

	assert_eq(spawner.spawn_points, arena.get_node("SpawnPoints"))
	assert_eq(spawner.camera_rig, arena.get_node("CameraRig"))
	assert_eq(spawner.spawn_points.get_child_count(), NetworkManager.MAX_PLAYERS)


func test_arena_wires_spawner_to_the_respawn_countdown() -> void:
	var arena: Node = autofree(ARENA_SCENE.instantiate())
	var spawner: PlayerSpawner = arena.get_node("PlayerSpawner")

	assert_true(spawner.countdown is RespawnCountdown)
	assert_eq(spawner.countdown, arena.get_node_or_null("RespawnCountdown"))


func test_spawned_cat_has_server_owned_full_health() -> void:
	var spawner: PlayerSpawner = autofree(PlayerSpawner.new())

	var cat: Cat = autofree(spawner._spawn_cat({"peer_id": 7, "position": Vector3(1, 0, 2), "color_index": 0}))
	var health: Health = cat.get_node("Health")

	assert_eq(cat.get_multiplayer_authority(), 7)
	assert_eq(health.get_multiplayer_authority(), 1)
	assert_eq(health.current, 100)
	assert_eq(health.maximum, 100)


const MARKER := Vector3(3, 0, 4)


## A spawner in the tree; run offline it spawns the cat of peer 1 on its own.
func _live_spawner(with_countdown: bool = true) -> PlayerSpawner:
	var level := Node3D.new()
	var players := Node3D.new()
	players.name = "Players"
	var points := Node3D.new()
	var marker := Marker3D.new()
	marker.position = MARKER
	points.add_child(marker)
	var rig := CameraRig.new()
	var spawner := PlayerSpawner.new()
	spawner.spawn_points = points
	spawner.camera_rig = rig
	spawner.spawn_path = NodePath("../Players")
	for node: Node in [players, points, rig]:
		level.add_child(node)
	if with_countdown:
		var countdown: RespawnCountdown = COUNTDOWN_SCENE.instantiate()
		level.add_child(countdown)
		spawner.countdown = countdown
	level.add_child(spawner)
	add_child_autofree(level)
	await wait_physics_frames(2)
	return spawner


func _local_cat(spawner: PlayerSpawner) -> Cat:
	var cat: Cat = spawner.get_node("../Players/1")
	cat.set_physics_process(false)
	return cat


func _kill_far_away(cat: Cat) -> void:
	cat.health.take_damage(100)
	cat.position = Vector3(9, 0, 9)
	cat.sync_position = cat.position
	cat.velocity = Vector3(1, 0, 0)


func test_respawn_moves_the_cat_and_restores_full_health() -> void:
	var spawner: PlayerSpawner = await _live_spawner()
	var cat := _local_cat(spawner)
	_kill_far_away(cat)

	spawner._respawn_cat(1, Vector3(5, 0, 6), 3)

	assert_eq(cat.life, 3)
	assert_eq(cat.position, Vector3(5, 0, 6))
	assert_eq(cat.sync_position, Vector3(5, 0, 6))
	assert_eq(cat.velocity, Vector3.ZERO)
	assert_eq(cat.health.current, 100)


func test_respawning_a_missing_cat_is_harmless() -> void:
	var spawner: PlayerSpawner = await _live_spawner()
	var cat := _local_cat(spawner)
	var before := cat.position

	spawner._respawn_cat(99, Vector3(5, 0, 6), 1)

	assert_eq(cat.position, before)
	assert_eq(spawner.get_node("../Players").get_child_count(), 1)


func test_dead_cat_returns_to_its_spawn_point_after_the_delay() -> void:
	var spawner: PlayerSpawner = await _live_spawner()
	spawner.respawn_delay = 0.3
	var cat := _local_cat(spawner)
	_kill_far_away(cat)

	await wait_seconds(0.1)
	assert_false(cat.health.is_alive())
	await wait_seconds(0.4)

	assert_eq(cat.health.current, 100)
	assert_eq(cat.position, MARKER)
	assert_eq(cat.life, 1)


func test_disconnecting_while_dead_cancels_the_respawn() -> void:
	var spawner: PlayerSpawner = await _live_spawner()
	spawner.respawn_delay = 0.2
	var cat := _local_cat(spawner)
	_kill_far_away(cat)
	watch_signals(cat.health)

	spawner._on_player_disconnected(1)
	await wait_seconds(0.4)

	assert_false(is_instance_valid(cat))
	assert_eq(spawner.get_node("../Players").get_child_count(), 0)


func test_local_cat_death_starts_the_countdown_at_the_respawn_delay() -> void:
	var spawner: PlayerSpawner = await _live_spawner()
	var cat := _local_cat(spawner)
	assert_false(spawner.countdown.visible)

	cat.health.take_damage(100)

	assert_true(spawner.countdown.visible)
	assert_eq((spawner.countdown.get_node("Label") as Label).text, "Respawning in 5")


func test_a_missing_countdown_is_reported_and_the_cat_still_spawns() -> void:
	var spawner: PlayerSpawner = await _live_spawner(false)

	_local_cat(spawner).health.take_damage(100)

	assert_push_error("countdown")
	assert_eq(spawner.get_node("../Players").get_child_count(), 1)
