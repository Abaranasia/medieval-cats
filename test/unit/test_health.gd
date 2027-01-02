extends GutTest
## Server-owned health; the offline peer of a headless run acts as the server.


func _health(maximum: int) -> Health:
	var health := Health.new()
	health.setup(maximum)
	add_child_autofree(health)
	watch_signals(health)
	return health


func test_damage_lowers_health_and_reports_it() -> void:
	var health := _health(5)

	health.take_damage(2)

	assert_eq(health.current, 3)
	assert_signal_emitted_with_parameters(health, "changed", [3, 5])
	assert_signal_not_emitted(health, "died")


func test_lethal_damage_clamps_to_zero_and_dies_exactly_once() -> void:
	var health := _health(1)

	health.take_damage(3)
	health.take_damage(3)

	assert_eq(health.current, 0)
	assert_false(health.is_alive())
	assert_signal_emit_count(health, "died", 1)
	assert_signal_emit_count(health, "changed", 1)


func test_non_positive_damage_cannot_heal() -> void:
	var health := _health(5)
	health.take_damage(2)

	health.take_damage(-10)

	assert_eq(health.current, 3)


func test_heal_restores_part_of_the_health_up_to_the_maximum() -> void:
	for case: Array in [[70, 70], [20, 100]]: # Damage taken, health after a heal of 40.
		var health := _health(100)
		health.take_damage(case[0])

		health.heal(40)

		assert_eq(health.current, case[1])
		assert_signal_emitted_with_parameters(health, "changed", [case[1], 100])


func test_heal_ignores_the_dead_the_unhurt_and_non_positive_amounts() -> void:
	var dead := _health(100)
	dead.take_damage(100)
	var full := _health(100)
	var hurt := _health(100)
	hurt.take_damage(10)
	assert_eq([dead.is_hurt(), full.is_hurt(), hurt.is_hurt()], [false, false, true])

	dead.heal(40)
	full.heal(40)
	hurt.heal(0)
	hurt.heal(-40)

	assert_eq([dead.current, full.current, hurt.current], [0, 100, 90])
	assert_signal_emit_count(dead, "changed", 1)
	assert_signal_not_emitted(full, "changed")
	assert_signal_emit_count(hurt, "changed", 1)
