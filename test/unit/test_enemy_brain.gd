extends GutTest
## Chase decision only; attacking arrives with the windup states.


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
