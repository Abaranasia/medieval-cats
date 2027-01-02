class_name RespawnCountdown
extends CanvasLayer
## Centered "Respawning in N" shown while the tracked cat is dead. The number is a
## local estimate; only the server's respawn restores the health and hides it.

const TEXT := "Respawning in %d"

var _seconds_left: float = 0.0

@onready var _label: Label = $Label


func track(health: Health, delay: float) -> void:
	health.changed.connect(_on_health_changed.bind(delay))


## Rounded up, and never below 1 while a late respawn is still awaited.
static func seconds_shown(seconds_left: float) -> int:
	return maxi(1, ceili(seconds_left))


func _process(delta: float) -> void:
	if not visible:
		return
	_seconds_left -= delta
	_show_seconds()


func _on_health_changed(current: int, _maximum: int, delay: float) -> void:
	visible = current <= 0
	if visible:
		_seconds_left = delay
		_show_seconds()


func _show_seconds() -> void:
	_label.text = TEXT % seconds_shown(_seconds_left)
