extends GutTest
## Flat (XZ) reach and arc checks; a yaw of 0 faces +Z, like the cat.

const HALF_ANGLE := PI / 3.0


func test_reach_is_inclusive_and_ignores_height() -> void:
	assert_true(CombatRules.is_in_reach(Vector3.ZERO, Vector3(0, 0, 1.8), 1.8))
	assert_false(CombatRules.is_in_reach(Vector3.ZERO, Vector3(0, 0, 1.81), 1.8))
	assert_true(CombatRules.is_in_reach(Vector3.ZERO, Vector3(1.0, 50.0, 0), 1.8))


func test_arc_accepts_up_to_the_half_angle_on_both_sides() -> void:
	for degrees: float in [0.0, 59.0, 60.0, -60.0]:
		var target := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(degrees))
		assert_true(CombatRules.is_in_arc(Vector3.ZERO, 0.0, target, 1.8, HALF_ANGLE), str(degrees))
	for degrees: float in [61.0, -61.0, 180.0]:
		var target := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(degrees))
		assert_false(CombatRules.is_in_arc(Vector3.ZERO, 0.0, target, 1.8, HALF_ANGLE), str(degrees))


func test_arc_follows_yaw_and_still_requires_reach() -> void:
	var east := Vector3(1, 0, 0)
	assert_true(CombatRules.is_in_arc(Vector3.ZERO, PI / 2.0, east, 1.8, HALF_ANGLE))
	assert_false(CombatRules.is_in_arc(Vector3.ZERO, -PI / 2.0, east, 1.8, HALF_ANGLE))
	assert_false(CombatRules.is_in_arc(Vector3.ZERO, PI / 2.0, east * 3.0, 1.8, HALF_ANGLE))
