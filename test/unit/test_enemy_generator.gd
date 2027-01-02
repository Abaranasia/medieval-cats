extends GutTest
## A generator on its own: health, destruction and what it blocks.

const GENERATOR_PATH := "res://scenes/enemy/enemy_generator.tscn"
const ENEMY_SCENE := preload("res://scenes/enemy/enemy.tscn")
const CAT_SCENE := preload("res://scenes/player/cat.tscn")


func _generator() -> EnemyGenerator:
	var generator: EnemyGenerator = (load(GENERATOR_PATH) as PackedScene).instantiate()
	add_child_autofree(generator)
	return generator


## A body of `scene` standing 2 m short of the origin, its physics off.
func _body(scene: PackedScene) -> CharacterBody3D:
	var body: CharacterBody3D = scene.instantiate()
	body.position = Vector3(0, 0, -2)
	(body.get_node("Health") as Health).setup(100)
	add_child_autofree(body)
	body.set_physics_process(false)
	return body


## Whether walking 4 m through the origin is stopped.
func _is_blocked(body: CharacterBody3D) -> bool:
	return body.test_move(body.global_transform, Vector3(0, 0, 4))


func test_a_generator_starts_with_150_health_on_its_label() -> void:
	var generator := _generator()

	assert_true(generator.is_in_group("generators"))
	assert_eq(generator.health.current, 150)
	assert_eq(generator.health.maximum, 150)
	assert_eq((generator.get_node("HealthLabel") as Label3D).text if generator.has_node("HealthLabel") else "", "150")


func test_six_default_sword_hits_destroy_it_for_good() -> void:
	var generator := _generator()
	var damage := (autofree(CAT_SCENE.instantiate()) as Cat).attack_damage
	watch_signals(generator.health)

	for hit in 5:
		generator.health.take_damage(damage)
	assert_eq(generator.health.current, 25)
	assert_signal_not_emitted(generator.health, "died")
	generator.health.take_damage(damage)
	generator.health.take_damage(damage)
	await wait_physics_frames(2)

	assert_eq(generator.health.current, 0)
	assert_signal_emit_count(generator.health, "died", 1)
	assert_true(is_instance_valid(generator) and generator.is_inside_tree(), "stays as a node")


func test_the_glow_stands_above_the_walls_and_goes_out_with_the_label() -> void:
	var generator := _generator()
	var glow := generator.get_node_or_null("Glow") as MeshInstance3D
	var label := generator.get_node_or_null("HealthLabel") as Label3D
	assert_not_null(glow)
	assert_not_null(label)
	if glow == null or label == null:
		return
	assert_gt(glow.position.y + glow.mesh.get_aabb().position.y, MapBuilder.WALL_HEIGHT)
	assert_true((glow.material_override as StandardMaterial3D).emission_enabled)
	assert_true(glow.visible and label.visible)

	generator.health.take_damage(150)

	assert_false(glow.visible)
	assert_false(label.visible)


func test_damage_flashes_the_body() -> void:
	var generator := _generator()
	var body := generator.get_node_or_null("Body") as MeshInstance3D
	assert_not_null(body)
	if body == null:
		return
	var rest := (body.material_override as StandardMaterial3D).albedo_color

	generator.health.take_damage(25)
	assert_eq((body.material_override as StandardMaterial3D).albedo_color, EnemyGenerator.FLASH_COLOR)
	await wait_seconds(0.4)

	assert_eq((body.material_override as StandardMaterial3D).albedo_color, rest)


func test_it_blocks_a_cat_but_not_an_enemy_until_destroyed() -> void:
	var generator := _generator()
	var cat := _body(CAT_SCENE)
	var enemy := _body(ENEMY_SCENE)
	await wait_physics_frames(2)

	assert_true(_is_blocked(cat), "cat")
	assert_false(_is_blocked(enemy), "enemy")

	generator.health.take_damage(150)
	await wait_physics_frames(2)

	assert_false(_is_blocked(cat), "cat, destroyed")
	assert_false(_is_blocked(enemy), "enemy, destroyed")
