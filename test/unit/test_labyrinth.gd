extends GutTest
## The labyrinth level opened without a session: map, wiring, spawns and respawn.

const LEVEL_PATH := "res://scenes/levels/labyrinth.tscn"


## Not in the tree yet, so nothing is built and nothing spawns.
func _level() -> Node:
	assert_true(ResourceLoader.exists(LEVEL_PATH), "level scene exists")
	if not ResourceLoader.exists(LEVEL_PATH):
		return null
	return (load(LEVEL_PATH) as PackedScene).instantiate()


## In the tree and past the ready barrier, which opens at once when offline.
func _run_level(map_seed: int) -> Node:
	var level := _level()
	if level == null:
		return null
	level.standalone_seed = map_seed
	add_child_autofree(level)
	await wait_physics_frames(2)
	for body: Node in get_tree().get_nodes_in_group("cats") + get_tree().get_nodes_in_group("enemies"):
		body.set_physics_process(false)
	return level


func _in_start_room(level: Labyrinth, point: Vector3) -> bool:
	return level.layout.rooms[0].has_point(level.layout.world_to_cell(point))


func test_level_wires_spawners_camera_countdown_and_objective() -> void:
	var level := _level()
	if level == null:
		return
	autofree(level)
	var players: PlayerSpawner = level.get_node("PlayerSpawner")
	var enemies: EnemySpawner = level.get_node("EnemySpawner")

	assert_eq(players.spawn_points, level.get_node("SpawnPoints"))
	assert_eq(players.camera_rig, level.get_node("CameraRig"))
	assert_eq(players.countdown, level.get_node("RespawnCountdown"))
	assert_eq(players.get_node(players.spawn_path), level.get_node("Players"))
	assert_eq(enemies.spawn_points, level.get_node("Generators"))
	assert_eq(enemies.slot_count, MapGenerator.GENERATORS)
	assert_eq(enemies.get_node(enemies.spawn_path), level.get_node("Enemies"))
	assert_null(level.get_node_or_null("EnemySpawnPoints"))
	var objective := level.get_node_or_null("LevelObjective") as LevelObjective
	assert_not_null(objective)
	if objective != null:
		assert_eq(objective.generators, level.get_node("Generators"))
		assert_true(objective.completed.is_connected(enemies.clear_enemies))


func test_standalone_level_builds_the_map_of_its_seed_before_spawning() -> void:
	var level: Labyrinth = await _run_level(7)
	if level == null:
		return
	var expected := MapGenerator.generate(7)

	assert_eq(level.layout.tiles, expected.tiles)
	assert_eq(level.get_node("Geometry/Walls").get_child_count(), MapBuilder.wall_rects(expected).size() * 2)
	assert_eq(level.get_node("SpawnPoints").get_child_count(), NetworkManager.MAX_PLAYERS)
	assert_push_error_count(0)


func test_standalone_level_spawns_one_cat_in_the_start_room_and_an_enemy_per_generator() -> void:
	var level: Labyrinth = await _run_level(7)
	if level == null:
		return

	assert_eq(level.get_node("Players").get_child_count(), 1)
	assert_true(_in_start_room(level, (level.get_node("Players/1") as Cat).position))
	var enemies := level.get_node("Enemies").get_children()
	# They have already walked a little, so compare tiles.
	assert_eq(enemies.map(func(enemy: Enemy) -> Vector2i: return level.layout.world_to_cell(enemy.position)),
			level.layout.generator_sites)


func test_a_cat_that_died_far_away_respawns_in_the_start_room() -> void:
	var level: Labyrinth = await _run_level(7)
	if level == null:
		return
	(level.get_node("PlayerSpawner") as PlayerSpawner).respawn_delay = 0.2
	var cat: Cat = level.get_node("Players/1")
	cat.position = level.layout.cell_to_world(level.layout.generator_sites[0])
	cat.sync_position = cat.position
	assert_false(_in_start_room(level, cat.position))

	cat.health.take_damage(cat.max_health)
	await wait_seconds(0.4)

	assert_eq(cat.health.current, cat.max_health)
	assert_true(_in_start_room(level, cat.position))


func test_victory_removes_the_enemies_for_good_while_cats_still_move_and_respawn() -> void:
	var level: Labyrinth = await _run_level(7)
	if level == null:
		return
	var spawner: EnemySpawner = level.get_node("EnemySpawner")
	spawner.respawn_delay = 0.2
	(level.get_node("PlayerSpawner") as PlayerSpawner).respawn_delay = 0.2
	var enemies := level.get_node("Enemies")
	(enemies.get_child(0) as Enemy).health.take_damage(spawner.enemy_health) # Leaves one pending.

	for generator: EnemyGenerator in level.get_node("Generators").get_children():
		generator.health.take_damage(generator.max_health)
	await wait_seconds(0.4)

	assert_eq(enemies.get_child_count(), 0)
	assert_true((level.get_node("LevelObjective/Victory") as Label).visible)
	var cat: Cat = level.get_node("Players/1")
	var before := cat.position
	cat.set_physics_process(true)
	Input.action_press("move_right")
	await wait_physics_frames(15)
	Input.action_release("move_right")
	assert_gt(cat.position.distance_to(before), 0.5, "the cat moves")

	cat.health.take_damage(cat.max_health)
	await wait_seconds(0.4)
	assert_eq(cat.health.current, cat.max_health)


func test_the_level_reports_its_seed_and_checksum() -> void:
	var level: Labyrinth = await _run_level(1)
	if level == null:
		return

	assert_eq(level.describe(), "seed 1, checksum 1866012420")


func test_each_generator_site_gets_a_full_health_generator() -> void:
	for map_seed: int in [7, 8]:
		var level: Labyrinth = await _run_level(map_seed)
		if level == null:
			return
		var sites := level.layout.generator_sites
		assert_eq(sites.size(), 4)
		for i in sites.size():
			var generator := level.get_node_or_null("Generators/Generator%d" % i) as EnemyGenerator
			assert_not_null(generator, "seed %d, generator %d" % [map_seed, i])
			if generator == null:
				continue
			assert_eq(generator.position, level.layout.cell_to_world(sites[i]))
			assert_eq(generator.hit_id, -1 - i)
			assert_eq((generator.get_node("HealthLabel") as Label3D).text, "150")
		level.free() # Before the next one, whose bodies must not overlap these.


func test_each_healing_site_gets_a_pickup_that_glows_above_the_walls() -> void:
	var level: Labyrinth = await _run_level(7)
	if level == null:
		return
	for i in MapGenerator.HEALING_SITES:
		var pickup := level.get_node_or_null("Pickups/Pickup%d" % i) as HealingPickup
		assert_not_null(pickup, "pickup %d" % i)
		if pickup == null:
			continue
		assert_eq(pickup.position, level.layout.cell_to_world(level.layout.healing_sites[i]))
		var glow := pickup.get_node_or_null("Glow") as MeshInstance3D
		assert_not_null(glow)
		if glow != null:
			assert_gt((glow.transform * glow.get_aabb()).position.y, MapBuilder.WALL_HEIGHT)
		assert_eq(pickup.find_children("*", "CollisionObject3D", true, false), [] as Array[Node])


func test_pickups_keep_healing_after_victory() -> void:
	var level: Labyrinth = await _run_level(7)
	if level == null:
		return
	for generator: EnemyGenerator in level.get_node("Generators").get_children():
		generator.health.take_damage(generator.max_health)
	var cat: Cat = level.get_node("Players/1")
	cat.position = level.layout.cell_to_world(level.layout.healing_sites[0])
	cat.sync_position = cat.position

	cat.health.take_damage(70)
	await wait_physics_frames(3)

	assert_eq(cat.health.current, 70)


func test_the_test_arena_has_no_pickups() -> void:
	var arena: Node = autofree((load("res://scenes/levels/test_arena.tscn") as PackedScene).instantiate())

	assert_gt(arena.get_child_count(), 0)
	assert_eq(arena.find_children("*", "", true, false).filter(
			func(node: Node) -> bool: return node is HealingPickup), [])
