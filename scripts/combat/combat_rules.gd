class_name CombatRules
## Pure hit geometry on the ground plane (Y is ignored). A yaw of 0 faces +Z.

## Angle slack so that a target exactly on the arc edge counts despite float error.
const ANGLE_EPSILON := 0.0001


static func flat_offset(origin: Vector3, target: Vector3) -> Vector2:
	return Vector2(target.x - origin.x, target.z - origin.z)


static func is_in_reach(origin: Vector3, target: Vector3, reach: float) -> bool:
	return flat_offset(origin, target).length() <= reach + 0.00001


## `half_angle` is in radians.
static func is_in_arc(origin: Vector3, yaw: float, target: Vector3, reach: float, half_angle: float) -> bool:
	if not is_in_reach(origin, target, reach):
		return false
	var forward := Vector2(sin(yaw), cos(yaw))
	return absf(forward.angle_to(flat_offset(origin, target))) <= half_angle + ANGLE_EPSILON
