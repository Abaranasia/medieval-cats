class_name EnemyBrain
extends RefCounted
## Pure enemy decisions, testable without a scene: chase, wind up, strike, recover.

enum State { CHASE, WINDUP, RECOVER }

## The enemy stops this close to its target and starts a windup (meters).
var stop_distance: float = 1.4
## A strike lands if the target is still this close when the windup ends (meters).
var strike_reach: float = 1.8
var windup_seconds: float = 0.5
var recovery_seconds: float = 0.8

var state: State = State.CHASE

var _time_left: float = 0.0


## `target_distance` is INF when there is no living cat.
func wants_to_move(target_distance: float) -> bool:
	return state == State.CHASE and target_distance != INF and target_distance > stop_distance


## Advances the attack by `delta` seconds; true on the one tick where a strike lands.
func tick(delta: float, target_distance: float) -> bool:
	if state == State.CHASE:
		if target_distance <= stop_distance:
			_enter(State.WINDUP, windup_seconds)
		return false

	_time_left -= delta
	if _time_left > 0.0:
		return false
	if state == State.RECOVER:
		state = State.CHASE
		return false
	_enter(State.RECOVER, recovery_seconds)
	return target_distance <= strike_reach


func _enter(next: State, seconds: float) -> void:
	state = next
	_time_left = seconds
