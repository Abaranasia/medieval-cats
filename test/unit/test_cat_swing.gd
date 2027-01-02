extends GutTest
## Sword swing and server hit validation; the offline peer is both owner and server.

const ENEMY_SCENE := preload("res://scenes/enemy/enemy.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")
const GENERATOR_SCENE := preload("res://scenes/enemy/enemy_generator.tscn")

var _next_id: int = 0


func _enemy(at: Vector3) -> Enemy:
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	(enemy.get_node("Health") as Health).setup(75)
	_next_id += 1
	enemy.enemy_id = _next_id
	enemy.position = at
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	return enemy


func _generator(at: Vector3, index: int = 0) -> EnemyGenerator:
	var generator: EnemyGenerator = GENERATOR_SCENE.instantiate()
	generator.index = index
	generator.position = at
	add_child_autofree(generator)
	return generator


func _cat(at: Vector3 = Vector3.ZERO) -> Cat:
	var cat: Cat = CAT_SCENE.instantiate()
	cat.position = at
	(cat.get_node("Health") as Health).setup(100)
	add_child_autofree(cat)
	cat.set_physics_process(false)
	return cat


func test_cat_is_grouped_layered_and_bound_to_left_click() -> void:
	var cat := _cat()

	assert_true(cat.is_in_group("cats"))
	assert_eq(cat.collision_layer, 2)
	assert_eq(cat.collision_mask, 3)
	var click: InputEventMouseButton = InputMap.action_get_events("attack")[0]
	assert_eq(click.button_index, MOUSE_BUTTON_LEFT)


func test_sword_keeps_its_own_material_when_fur_is_applied() -> void:
	var cat := _cat()
	var sword: MeshInstance3D = cat.get_node("Visual/ShoulderRight/Sword")

	assert_ne(sword.material_override, (cat.get_node("Visual/Torso") as MeshInstance3D).material_override)


func test_attack_hits_every_enemy_in_the_arc_once() -> void:
	var cat := _cat()
	_cat(Vector3(0, 0, 1.0))
	var left := _enemy(Vector3(-0.8, 0, 1.0))
	var right := _enemy(Vector3(0.8, 0, 1.0))
	var behind := _enemy(Vector3(0, 0, -1.0))

	cat.try_attack()

	assert_eq(left.health.current, 50)
	assert_eq(right.health.current, 50)
	assert_eq(behind.health.current, 75)


func test_attack_during_cooldown_does_not_swing() -> void:
	var cat := _cat()
	var enemy := _enemy(Vector3(0, 0, 1.0))
	var visuals: CatVisuals = cat.get_node("Visual")
	cat.try_attack()
	visuals._process(1.0) # Lets the first swing finish.

	cat.try_attack()

	assert_false(visuals.is_swinging())
	assert_eq(enemy.health.current, 50)


func test_swing_raises_the_sword_arm_then_returns() -> void:
	var cat := _cat()
	var visuals: CatVisuals = cat.get_node("Visual")
	var arm: Node3D = cat.get_node("Visual/ShoulderRight")

	cat.try_attack()
	visuals._process(0.01)
	assert_lt(arm.rotation.x, -1.0)

	visuals._process(1.0)
	visuals._process(0.01)
	assert_almost_eq(arm.rotation.x, 0.0, 0.01)


func test_server_accepts_an_off_arc_hit_within_tolerance() -> void:
	var cat := _cat()
	var behind := _enemy(Vector3(0, 0, -3.0)) # Beyond reach 1.8, within 1.8 + 1.5.

	cat._swing(PackedInt32Array([behind.enemy_id]))

	assert_eq(behind.health.current, 50)


func test_server_rejects_far_dead_unknown_and_duplicate_targets() -> void:
	var cat := _cat()
	var far := _enemy(Vector3(0, 0, 3.4))
	var dead := _enemy(Vector3(0, 0, 1.0))
	dead.health.take_damage(75)
	var near := _enemy(Vector3(0, 0, 1.0))
	watch_signals(dead.health)

	cat._swing(PackedInt32Array([far.enemy_id, dead.enemy_id, 999, near.enemy_id, near.enemy_id]))

	assert_eq(far.health.current, 75)
	assert_signal_not_emitted(dead.health, "changed")
	assert_eq(near.health.current, 50)


func test_server_rejects_a_swing_before_the_cooldown() -> void:
	var cat := _cat()
	var enemy := _enemy(Vector3(0, 0, 1.0))
	var ids := PackedInt32Array([enemy.enemy_id])

	cat._swing(ids)
	cat._swing(ids)

	assert_eq(enemy.health.current, 50)


func test_server_tolerates_a_slightly_early_swing() -> void:
	var cat := _cat()
	var enemy := _enemy(Vector3(0, 0, 1.0))
	var ids := PackedInt32Array([enemy.enemy_id])

	cat._swing(ids)
	OS.delay_msec(300) # Wall clock, which the cooldown reads.
	cat._swing(ids)

	assert_eq(enemy.health.current, 25)


func test_server_measures_range_from_the_synced_position() -> void:
	var cat := _cat(Vector3(0, 0, 20.0)) # The smoothed copy lags far behind...
	cat.sync_position = Vector3.ZERO # ...but its owner is next to the enemy.
	var enemy := _enemy(Vector3(0, 0, 1.0))

	cat._swing(PackedInt32Array([enemy.enemy_id]))

	assert_eq(enemy.health.current, 50)


func test_attack_input_swings_the_owned_cat() -> void:
	var cat := _cat()
	var enemy := _enemy(Vector3(0, 0, 1.0))
	var press := InputEventAction.new()
	press.action = "attack"
	press.pressed = true

	cat._unhandled_input(press)

	assert_eq(enemy.health.current, 50)


func test_going_down_cancels_the_swing() -> void:
	var cat := _cat()
	var visuals: CatVisuals = cat.get_node("Visual")
	cat.try_attack()

	visuals.set_down(true)

	assert_false(visuals.is_swinging())


func test_one_swing_hits_each_enemy_and_generator_once_and_no_cat() -> void:
	var cat := _cat()
	var other := _cat(Vector3(0, 0, 1.5))
	var left := _enemy(Vector3(-0.8, 0, 1.0))
	var right := _enemy(Vector3(0.8, 0, 1.0))
	var generator := _generator(Vector3(0, 0, 1.2))
	var behind := _generator(Vector3(0, 0, -1.2), 1)

	cat.try_attack()

	assert_eq([left.health.current, right.health.current], [50, 50])
	assert_eq([generator.health.current, behind.health.current], [125, 150])
	assert_eq(other.health.current, 100)


func test_enemy_0_and_generator_0_are_hit_only_by_their_own_id() -> void:
	var enemy := _enemy(Vector3(0, 0, 1.0))
	enemy.enemy_id = 0
	var generator := _generator(Vector3(0, 0, 1.0))

	_cat()._swing(PackedInt32Array([0]))
	assert_eq([enemy.health.current, generator.health.current], [50, 150])

	_cat()._swing(PackedInt32Array([-1]))
	assert_eq([enemy.health.current, generator.health.current], [50, 125])


func test_server_rejects_far_repeated_early_and_destroyed_generator_hits() -> void:
	var cat := _cat()
	var far := _generator(Vector3(0, 0, 3.4))
	var destroyed := _generator(Vector3(0, 0, 1.0), 1)
	destroyed.health.take_damage(150)
	var near := _generator(Vector3(0, 0, 1.0), 2)
	watch_signals(destroyed.health)

	cat._swing(PackedInt32Array([-1, -2, -3, -3]))
	cat._swing(PackedInt32Array([-3]))

	assert_eq(far.health.current, 150)
	assert_signal_not_emitted(destroyed.health, "changed")
	assert_eq(near.health.current, 125)
