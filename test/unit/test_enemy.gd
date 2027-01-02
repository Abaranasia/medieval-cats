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
	assert_eq(sync.replication_config.get_properties(), [NodePath(".:sync_position"), NodePath(".:sync_yaw")] as Array[NodePath])
