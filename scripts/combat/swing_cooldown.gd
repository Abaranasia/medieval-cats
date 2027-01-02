class_name SwingCooldown
extends RefCounted
## Cooldown that may accept an early use (network jitter) without raising the average rate.

var duration: float

var _next: float = -INF


func _init(cooldown_duration: float = 0.4) -> void:
	duration = cooldown_duration


## `now` is in seconds.
func try_use(now: float, tolerance: float = 0.0) -> bool:
	if now < _next - tolerance:
		return false
	# Scheduling from the planned time, not from `now`, is what caps the rate.
	_next = maxf(now, _next) + duration
	return true
