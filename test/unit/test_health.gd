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
