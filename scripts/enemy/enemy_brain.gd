class_name EnemyBrain
extends RefCounted
## Pure enemy decisions, testable without a scene.

## The enemy stops this close to its target (meters).
var stop_distance: float = 1.4


## `target_distance` is INF when there is no living cat.
func wants_to_move(target_distance: float) -> bool:
	return target_distance != INF and target_distance > stop_distance
