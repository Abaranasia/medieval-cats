extends GutTest
## Chase decision and telegraphed strike timing.


## A brain whose windup has just started.
func _winding_up() -> EnemyBrain:
	var brain := EnemyBrain.new()
	brain.windup_seconds = 0.5
	brain.recovery_seconds = 0.75
	brain.tick(0.25, 1.0)
	return brain


func test_moves_toward_a_distant_target() -> void:
	var brain := EnemyBrain.new()

	assert_true(brain.wants_to_move(5.0))


func test_stops_once_within_reach() -> void:
	var brain := EnemyBrain.new()
	brain.stop_distance = 1.4

	assert_false(brain.wants_to_move(1.4))
	assert_false(brain.wants_to_move(0.5))
	assert_true(brain.wants_to_move(1.5))


func test_does_not_move_without_a_target() -> void:
	assert_false(EnemyBrain.new().wants_to_move(INF))


func test_starts_a_windup_only_within_start_reach() -> void:
	var brain := EnemyBrain.new()

	brain.tick(0.25, 1.5)
	assert_eq(brain.state, EnemyBrain.State.CHASE)
	brain.tick(0.25, INF)
	assert_eq(brain.state, EnemyBrain.State.CHASE)

	assert_false(brain.tick(0.25, 1.4))
	assert_eq(brain.state, EnemyBrain.State.WINDUP)


func test_does_not_strike_before_the_windup_ends() -> void:
	var brain := _winding_up()

	assert_false(brain.tick(0.25, 1.0))
	assert_eq(brain.state, EnemyBrain.State.WINDUP)
	assert_true(brain.tick(0.25, 1.0))
	assert_eq(brain.state, EnemyBrain.State.RECOVER)


func test_strike_misses_a_target_that_escaped_or_vanished() -> void:
	for distance: float in [1.9, INF]:
		var brain := _winding_up()

		assert_false(brain.tick(0.5, distance), "distance %s" % distance)
		assert_eq(brain.state, EnemyBrain.State.RECOVER)


func test_strike_reaches_further_than_the_start_distance() -> void:
	assert_true(_winding_up().tick(0.5, 1.8))


func test_stands_still_and_holds_until_recovered() -> void:
	var brain := _winding_up()
	assert_false(brain.wants_to_move(5.0))
	brain.tick(0.5, 1.0)

	assert_false(brain.tick(0.5, 1.0))
	assert_false(brain.wants_to_move(5.0))
	assert_eq(brain.state, EnemyBrain.State.RECOVER)
	brain.tick(0.25, 1.0)

	assert_eq(brain.state, EnemyBrain.State.CHASE)
	assert_true(brain.wants_to_move(5.0))
