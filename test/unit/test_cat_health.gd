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
