extends GutTest
## The local player's "Respawning in N"; time is advanced by hand.

const COUNTDOWN_SCENE := preload("res://scenes/ui/respawn_countdown.tscn")


func _health() -> Health:
	var health := Health.new()
	health.setup(100)
	add_child_autofree(health)
	return health


func _countdown(health: Health) -> RespawnCountdown:
	var countdown: RespawnCountdown = COUNTDOWN_SCENE.instantiate()
	add_child_autofree(countdown)
	countdown.set_process(false)
	countdown.track(health, 5.0)
	return countdown


func _text(countdown: RespawnCountdown) -> String:
	return (countdown.get_node("Label") as Label).text


func test_seconds_are_rounded_up_and_never_below_one() -> void:
	assert_eq(RespawnCountdown.seconds_shown(5.0), 5)
	assert_eq(RespawnCountdown.seconds_shown(4.0), 4)
	assert_eq(RespawnCountdown.seconds_shown(3.2), 4)
	assert_eq(RespawnCountdown.seconds_shown(0.0), 1)
	assert_eq(RespawnCountdown.seconds_shown(-3.0), 1)


func test_shows_only_from_death_until_restore() -> void:
	var health := _health()
	var countdown := _countdown(health)
	assert_false(countdown.visible, "hidden while alive")

	health.take_damage(40)
	assert_false(countdown.visible, "hidden when only hurt")

	health.take_damage(60)
	assert_true(countdown.visible)
	assert_eq(_text(countdown), "Respawning in 5")

	health.restore()
	assert_false(countdown.visible)


func test_counts_down_and_holds_at_one_when_the_respawn_is_late() -> void:
	var health := _health()
	var countdown := _countdown(health)
	health.take_damage(100)

	countdown._process(1.0)
	assert_eq(_text(countdown), "Respawning in 4")

	countdown._process(8.0)
	assert_eq(_text(countdown), "Respawning in 1")
	assert_true(countdown.visible)


func test_a_second_death_restarts_from_the_full_delay() -> void:
	var health := _health()
	var countdown := _countdown(health)
	health.take_damage(100)
	countdown._process(3.0)
	health.restore()

	health.take_damage(100)

	assert_eq(_text(countdown), "Respawning in 5")


func test_label_is_centered_and_ignores_the_mouse() -> void:
	var countdown := _countdown(_health())
	var label: Label = countdown.get_node("Label")

	assert_eq([label.anchor_left, label.anchor_top, label.anchor_right, label.anchor_bottom],
			[0.0, 0.0, 1.0, 1.0])
	assert_eq(label.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(label.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)
	assert_eq(label.mouse_filter, Control.MOUSE_FILTER_IGNORE)
