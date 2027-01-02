extends GutTest
## Enemy chase, replication setup and health feedback, with the offline peer as server.

const ENEMY_SCENE := preload("res://scenes/enemy/enemy.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")


func _enemy(max_health: int = 75) -> Enemy:
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	(enemy.get_node("Health") as Health).setup(max_health)
	add_child_autofree(enemy)
	return enemy


func _cat(at: Vector3) -> Cat:
	var cat: Cat = CAT_SCENE.instantiate()
	cat.position = at
	(cat.get_node("Health") as Health).setup(100)
	add_child_autofree(cat)
	cat.set_physics_process(false) # Keeps the target where the test put it.
	return cat


func test_chases_the_nearest_cat() -> void:
	_cat(Vector3(0, 0, -20))
	_cat(Vector3(6, 0, 0))
	var enemy := _enemy()

	await wait_physics_frames(10)

	assert_gt(enemy.position.x, 0.2)
	assert_almost_eq(enemy.position.z, 0.0, 0.01)
	assert_eq(enemy.sync_position, enemy.position)


func test_retargets_when_its_cat_leaves() -> void:
	var near := _cat(Vector3(4, 0, 0))
	_cat(Vector3(-9, 0, 0))
	var enemy := _enemy()
	await wait_physics_frames(5)

	near.free()
	var x := enemy.position.x
	await wait_physics_frames(10)

	assert_lt(enemy.position.x, x)


func test_stops_in_reach_and_stays_without_cats() -> void:
	var enemy := _enemy()
	await wait_physics_frames(5)
	assert_eq(Vector2(enemy.position.x, enemy.position.z), Vector2.ZERO)

	_cat(Vector3(1.0, 0, 0))
	await wait_physics_frames(5)

	assert_eq(Vector2(enemy.position.x, enemy.position.z), Vector2.ZERO)


func test_label_follows_health_and_damage_flashes() -> void:
	var enemy := _enemy(9)
	var label: Label3D = enemy.get_node("HealthLabel")
	var body: MeshInstance3D = enemy.get_node("Body")
	var base: Color = (body.material_override as StandardMaterial3D).albedo_color
	assert_eq(label.text, "9")

	enemy.health.take_damage(4)

	assert_eq(label.text, "5")
	assert_eq((body.material_override as StandardMaterial3D).albedo_color, Enemy.FLASH_COLOR)
	await wait_seconds(0.4)
	assert_eq((body.material_override as StandardMaterial3D).albedo_color, base)


func test_collides_with_world_and_enemies_but_not_cats() -> void:
	var enemy := _enemy()

	assert_eq(enemy.collision_layer, 4)
	assert_eq(enemy.collision_mask, 5)
	assert_true(enemy.is_in_group("enemies"))


func test_replicates_position_and_yaw_at_20_hz() -> void:
	var sync: MultiplayerSynchronizer = _enemy().get_node("MultiplayerSynchronizer")

	assert_eq(sync.replication_interval, 0.05)
	var config := sync.replication_config
	assert_eq(config.get_properties(), [NodePath(".:sync_position"), NodePath(".:sync_yaw"), NodePath(".:sync_windup")] as Array[NodePath])
	assert_eq(config.property_get_replication_mode(NodePath(".:sync_windup")), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)


## An enemy driven by hand, so each tick lasts exactly what the test says.
func _striker() -> Enemy:
	var enemy := _enemy()
	enemy.set_physics_process(false)
	return enemy


func _tint(enemy: Enemy) -> Color:
	return ((enemy.get_node("Body") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color


func test_tints_during_the_windup_and_strikes_once_when_it_ends() -> void:
	var cat := _cat(Vector3(1.0, 0, 0))
	var enemy := _striker()
	var base := _tint(enemy)

	enemy._simulate(0.25)
	assert_true(enemy.sync_windup)
	assert_eq(_tint(enemy), Enemy.WINDUP_COLOR)
	enemy._simulate(0.25)
	assert_eq(cat.health.current, 100)

	enemy._simulate(0.25)
	assert_eq(cat.health.current, 80)
	assert_false(enemy.sync_windup)
	assert_eq(_tint(enemy), base)

	enemy._simulate(0.25)
	assert_eq(cat.health.current, 80)


func test_keeps_the_cat_locked_at_windup_start() -> void:
	var locked := _cat(Vector3(1.2, 0, 0))
	var closer := _cat(Vector3(5.0, 0, 0))
	var enemy := _striker()
	enemy._simulate(0.25)

	closer.sync_position = Vector3(0.5, 0, 0)
	enemy._simulate(0.5)

	assert_eq(locked.health.current, 80)
	assert_eq(closer.health.current, 100)


func test_walking_out_of_reach_dodges_the_strike() -> void:
	var cat := _cat(Vector3(1.0, 0, 0))
	var enemy := _striker()
	enemy._simulate(0.25)

	cat.sync_position = Vector3(2.5, 0, 0)
	enemy._simulate(0.5)

	assert_eq(cat.health.current, 100)
	assert_false(enemy.sync_windup)


func test_dying_during_the_windup_cancels_the_strike() -> void:
	var cat := _cat(Vector3(1.0, 0, 0))
	var enemy := _striker()
	enemy._simulate(0.25)

	enemy.health.take_damage(75)
	enemy._simulate(0.5)

	assert_eq(cat.health.current, 100)


func test_locked_cat_disconnecting_is_harmless() -> void:
	var leaver := _cat(Vector3(1.0, 0, 0))
	var other := _cat(Vector3(1.2, 0, 0))
	var enemy := _striker()
	enemy._simulate(0.25)

	leaver.free()
	enemy._simulate(0.5)

	assert_eq(other.health.current, 100)
	assert_false(enemy.sync_windup)


func test_locked_cat_queued_for_removal_takes_no_damage() -> void:
	var leaver := _cat(Vector3(1.0, 0, 0))
	var enemy := _striker()
	enemy._simulate(0.25)

	leaver.queue_free()
	enemy._simulate(0.5)

	assert_eq(leaver.health.current, 100)
	assert_false(enemy.sync_windup)


func test_damage_flash_returns_to_the_windup_tint() -> void:
	_cat(Vector3(1.0, 0, 0))
	var enemy := _striker()
	enemy._simulate(0.25)

	enemy.health.take_damage(5)
	await wait_seconds(0.4)

	assert_eq(_tint(enemy), Enemy.WINDUP_COLOR)


## A cup of real walls, open away from the cat standing below it.
func _u_wall() -> MapLayout:
	var rows: Array[String] = ["#######", "#.....#", "#.#.#.#", "#.###.#", "#.....#", "#######"]
	var layout := MapLayout.new(Vector2i(rows[0].length(), rows.size()))
	for y in rows.size():
		for x in rows[y].length():
			layout.tiles[y * layout.size.x + x] = int(rows[y][x] == ".")
	var holders: Array[Node3D] = []
	for i in 3:
		holders.append(add_child_autofree(Node3D.new()))
	MapBuilder.build(layout, holders[0], holders[1], holders[2])
	return layout


## An enemy inside the cup and a cat behind its base.
func _chase_in_u_wall(with_navigator: bool) -> Array:
	var layout := _u_wall()
	var cat := _cat(layout.cell_to_world(Vector2i(3, 4)))
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	(enemy.get_node("Health") as Health).setup(75)
	enemy.position = layout.cell_to_world(Vector2i(3, 2))
	if with_navigator:
		enemy.navigator = MapNavigator.new(layout)
	add_child_autofree(enemy)
	return [enemy, cat]


func test_reaches_a_cat_behind_a_u_shaped_wall() -> void:
	var chase := _chase_in_u_wall(true)
	var enemy: Enemy = chase[0]
	var cat: Cat = chase[1]

	for frame in 420:
		if cat.health.current < 100:
			break
		await wait_physics_frames(1)

	assert_lt(cat.health.current, 100, "a strike landed")
	assert_lte(CombatRules.flat_offset(enemy.position, cat.position).length(), enemy.strike_reach)


func test_without_a_navigator_the_u_shaped_wall_stops_it() -> void:
	var chase := _chase_in_u_wall(false)
	var enemy: Enemy = chase[0]
	var cat: Cat = chase[1]

	await wait_physics_frames(180)

	assert_gt(CombatRules.flat_offset(enemy.position, cat.position).length(), 2.5)
	assert_eq(cat.health.current, 100)
