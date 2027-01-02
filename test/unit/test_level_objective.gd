extends GutTest
## The shared goal: the generators-left counter, victory, and a level without generators.

const OBJECTIVE_SCENE := preload("res://scenes/ui/level_objective.tscn")
const GENERATOR_SCENE := preload("res://scenes/enemy/enemy_generator.tscn")

var _generators: Array[EnemyGenerator] = []


func _objective(count: int) -> LevelObjective:
	var parent: Node3D = add_child_autofree(Node3D.new())
	_generators.clear()
	for i in count:
		var generator: EnemyGenerator = GENERATOR_SCENE.instantiate()
		parent.add_child(generator)
		_generators.append(generator)
	var objective: LevelObjective = OBJECTIVE_SCENE.instantiate()
	objective.generators = parent
	watch_signals(objective)
	add_child_autofree(objective)
	return objective


## Text of the named label, or "" while it is missing or hidden.
func _shown(objective: LevelObjective, label_name: String) -> String:
	var label := objective.get_node_or_null(label_name) as Label
	return label.text if label != null and label.is_visible_in_tree() and objective.visible else ""


func test_the_counter_drops_with_every_destroyed_generator() -> void:
	var objective := _objective(4)
	assert_eq(_shown(objective, "Counter"), "Generators left: 4")

	_generators[2].health.take_damage(150)
	assert_eq(_shown(objective, "Counter"), "Generators left: 3")
	_generators[2].health.take_damage(150)
	_generators[0].health.take_damage(25)
	assert_eq(_shown(objective, "Counter"), "Generators left: 3")
	_generators[0].health.take_damage(125)

	assert_eq(_shown(objective, "Counter"), "Generators left: 2")
	assert_eq(_shown(objective, "Victory"), "")
	assert_signal_not_emitted(objective, "completed")


func test_the_last_generator_completes_the_level_once() -> void:
	var objective := _objective(2)

	for generator in _generators:
		generator.health.take_damage(150)
		generator.health.take_damage(150)

	assert_eq(_shown(objective, "Counter"), "Generators left: 0")
	assert_eq(_shown(objective, "Victory"), "Victory")
	assert_signal_emit_count(objective, "completed", 1)


func test_without_generators_it_logs_hides_and_never_completes() -> void:
	var objective := _objective(0)

	assert_push_error("LevelObjective")
	assert_false(objective.visible)
	assert_signal_not_emitted(objective, "completed")


func test_its_controls_ignore_the_mouse_and_leave_the_countdown_clear() -> void:
	var objective := _objective(1)
	var controls := objective.find_children("*", "Control", true, false)

	assert_eq(controls.size(), 2)
	for control: Control in controls:
		assert_eq(control.mouse_filter, Control.MOUSE_FILTER_IGNORE, control.name)
		assert_true(control.anchor_bottom <= 1.0 / 3.0, "%s stays in the upper third" % control.name)
