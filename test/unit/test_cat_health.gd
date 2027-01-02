extends GutTest
## Cat health feedback, death and what a dead cat can no longer do.

const ENEMY_SCENE := preload("res://scenes/enemy/enemy.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")


func _cat(at: Vector3 = Vector3.ZERO, max_health: int = 100) -> Cat:
	var cat: Cat = CAT_SCENE.instantiate()
	cat.position = at
	(cat.get_node("Health") as Health).setup(max_health)
	add_child_autofree(cat)
	cat.set_physics_process(false)
	return cat


func _fur(cat: Cat) -> StandardMaterial3D:
	return (cat.get_node("Visual/Torso") as MeshInstance3D).material_override


func test_label_follows_health_and_damage_flashes_the_fur() -> void:
	var cat := _cat(Vector3.ZERO, 9)
	var label: Label3D = cat.get_node("HealthLabel")
	var base: Color = _fur(cat).albedo_color
	assert_eq(label.text, "9")

	cat.health.take_damage(4)

	assert_eq(label.text, "5")
	assert_eq(_fur(cat).albedo_color, Cat.FLASH_COLOR)
	await wait_seconds(0.4)
	assert_eq(_fur(cat).albedo_color, base)


func _enemy(at: Vector3) -> Enemy:
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	(enemy.get_node("Health") as Health).setup(75)
	enemy.enemy_id = 1
	enemy.position = at
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	return enemy


func _dead_cat(at: Vector3 = Vector3.ZERO) -> Cat:
	var cat := _cat(at)
	cat.health.take_damage(100)
	return cat


func test_restore_refills_health_and_updates_the_label_without_flashing() -> void:
	var cat := _dead_cat()
	await wait_seconds(0.4)
	var base: Color = _fur(cat).albedo_color
	watch_signals(cat.health)

	cat.health.restore()

	assert_true(cat.health.is_alive())
	assert_signal_emitted_with_parameters(cat.health, "changed", [100, 100])
	assert_eq((cat.get_node("HealthLabel") as Label3D).text, "100")
	assert_eq(_fur(cat).albedo_color, base)


func test_dead_cat_takes_no_more_damage() -> void:
	var cat := _dead_cat()
	watch_signals(cat.health)

	cat.health.take_damage(20)

	assert_eq(cat.health.current, 0)
	assert_signal_not_emitted(cat.health, "changed")


func test_dead_cat_does_not_move() -> void:
	var cat := _dead_cat()
	cat.velocity = Vector3(5, 0, 0)
	Input.action_press("move_right")
	cat.set_physics_process(true)
	await wait_physics_frames(10)
	Input.action_release("move_right")

	assert_eq(cat.position, Vector3.ZERO)
	assert_eq(cat.velocity, Vector3.ZERO)


func test_dead_cat_neither_swings_nor_hits() -> void:
	var cat := _dead_cat()
	var enemy := _enemy(Vector3(0, 0, 1.0))

	cat.try_attack()

	assert_false((cat.get_node("Visual") as CatVisuals).is_swinging())
	assert_eq(enemy.health.current, 75)


func test_server_rejects_a_swing_from_a_dead_cat() -> void:
	var cat := _dead_cat()
	var enemy := _enemy(Vector3(0, 0, 1.0))

	cat._swing(PackedInt32Array([enemy.enemy_id]))

	assert_false((cat.get_node("Visual") as CatVisuals).is_swinging())
	assert_eq(enemy.health.current, 75)


func test_enemy_ignores_a_dead_cat_for_a_living_one() -> void:
	_dead_cat(Vector3(1.0, 0, 0))
	_cat(Vector3(-6.0, 0, 0))
	var enemy := _enemy(Vector3.ZERO)

	enemy.set_physics_process(true)
	await wait_physics_frames(10)

	assert_lt(enemy.position.x, -0.2)
	assert_false(enemy.sync_windup)


func test_enemy_stays_put_when_every_cat_is_dead() -> void:
	_dead_cat(Vector3(5.0, 0, 0))
	_dead_cat(Vector3(0, 0, 1.0))
	var enemy := _enemy(Vector3.ZERO)

	enemy._simulate(0.25)

	assert_eq(Vector2(enemy.position.x, enemy.position.z), Vector2.ZERO)
	assert_false(enemy.sync_windup)


func test_only_a_position_from_the_current_life_is_applied() -> void:
	var cat := _cat()
	cat.respawn_at(Vector3(1, 0, 1), 1)

	for other_life: int in [0, 2]:
		cat.sync_life_position = Vector4(9, 0, 9, other_life)
		assert_eq(cat.sync_position, Vector3(1, 0, 1), "life %d" % other_life)

	cat.sync_life_position = Vector4(4, 0, 5, 1)

	assert_eq(cat.sync_position, Vector3(4, 0, 5))
	assert_eq(cat.sync_life_position, Vector4(4, 0, 5, 1))


## ALWAYS, not on change: a position dropped around a respawn must be sent again.
func test_cat_replicates_life_position_yaw_and_velocity_every_interval() -> void:
	var sync: MultiplayerSynchronizer = _cat().get_node("MultiplayerSynchronizer")
	var config := sync.replication_config

	assert_eq(config.get_properties(), [
		NodePath(".:sync_life_position"), NodePath(".:sync_yaw"), NodePath(".:velocity"),
	] as Array[NodePath])
	for path: NodePath in config.get_properties():
		assert_eq(config.property_get_replication_mode(path),
				SceneReplicationConfig.REPLICATION_MODE_ALWAYS, str(path))


## World height of the lowest mesh vertex bound under the cat's visual.
func _lowest_point(cat: Cat) -> float:
	var lowest := INF
	for node in cat.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		lowest = minf(lowest, (mesh.global_transform * mesh.get_aabb()).position.y)
	return lowest


func test_down_cat_lies_on_its_side_without_sinking_into_the_floor() -> void:
	var cat := _cat(Vector3(2, 0, 3))
	cat.rotation.y = 1.2
	var visuals: CatVisuals = cat.get_node("Visual")

	visuals.set_down(true)

	assert_almost_eq(visuals.rotation.z, -PI / 2.0, 0.001)
	assert_almost_eq(visuals.position, Vector3(-0.7, 0.34, 0), Vector3.ONE * 0.001)
	assert_gt(_lowest_point(cat), -0.001, "no mesh below the floor")
	assert_lt(_lowest_point(cat), 0.05, "resting on the floor, not floating")


## Walking must not animate a corpse, and standing up must give the animation back.
func test_standing_up_restores_the_upright_animated_pose() -> void:
	var cat := _cat()
	var visuals: CatVisuals = cat.get_node("Visual")
	var hip: Node3D = cat.get_node("Visual/HipLeft")
	cat.velocity = Vector3(5, 0, 0)
	visuals.set_down(true)

	visuals._process(0.1)

	assert_eq(hip.rotation.x, 0.0)
	assert_almost_eq(visuals.position.y, 0.34, 0.001)

	visuals.set_down(false)

	assert_eq(visuals.rotation, Vector3.ZERO)
	assert_eq(visuals.position, Vector3.ZERO)
	visuals._process(0.1)
	assert_ne(hip.rotation.x, 0.0)


func test_a_corpse_blocks_no_one_until_it_respawns() -> void:
	var walker := _cat()
	var other := _cat(Vector3(1.5, 0, 0))
	var motion := Vector3(3, 0, 0)
	await wait_physics_frames(2)
	assert_true(walker.test_move(walker.global_transform, motion), "living cats collide")

	other.health.take_damage(100)
	await wait_physics_frames(2)

	assert_eq(other.collision_layer, 0)
	assert_false(walker.test_move(walker.global_transform, motion), "the corpse is passable")

	other.respawn_at(other.position, 1)
	await wait_physics_frames(2)

	assert_eq(other.collision_layer, 2)
	assert_true(walker.test_move(walker.global_transform, motion), "collision returns")


## The pose follows health: it appears on death only and clears on restore.
func test_death_lays_the_cat_down_and_restore_stands_it_up() -> void:
	var cat := _cat()
	var visuals: CatVisuals = cat.get_node("Visual")

	cat.health.take_damage(40)
	assert_eq(visuals.rotation.z, 0.0, "a hurt cat stays upright")

	cat.health.take_damage(60)
	assert_almost_eq(visuals.rotation.z, -PI / 2.0, 0.001)

	cat.health.restore()
	assert_eq(visuals.rotation.z, 0.0)


func test_partial_heal_updates_the_label_without_flashing_and_later_damage_flashes() -> void:
	var cat := _cat()
	var base: Color = _fur(cat).albedo_color
	cat.health.take_damage(70)
	await wait_seconds(0.4)

	cat.health.heal(40)

	assert_eq((cat.get_node("HealthLabel") as Label3D).text, "70")
	assert_eq(_fur(cat).albedo_color, base)

	cat.health.take_damage(5)

	assert_eq(_fur(cat).albedo_color, Cat.FLASH_COLOR)
