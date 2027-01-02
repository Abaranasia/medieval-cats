class_name Health
extends Node
## Server-owned health. take_damage() is the only damage path, heal() the only healing one.

signal changed(current: int, maximum: int)
signal died

var current: int = 0
var maximum: int = 0


## Called by the spawn function, so every peer starts from the same value.
func setup(max_health: int) -> void:
	maximum = max_health
	current = max_health


func is_alive() -> bool:
	return current > 0


## Server only; ignored elsewhere.
func take_damage(amount: int) -> void:
	if not multiplayer.is_server() or amount <= 0 or not is_alive():
		return
	_apply_health.rpc(maxi(current - amount, 0))


## Alive and below the maximum.
func is_hurt() -> bool:
	return is_alive() and current < maximum


## Server only; ignored elsewhere. Never revives and never passes the maximum.
func heal(amount: int) -> void:
	if not multiplayer.is_server() or amount <= 0 or not is_hurt():
		return
	_apply_health.rpc(mini(current + amount, maximum))


## Local only: every peer calls it from the server's respawn RPC.
func restore() -> void:
	current = maximum
	changed.emit(current, maximum)


@rpc("authority", "call_local", "reliable")
func _apply_health(value: int) -> void:
	current = value
	changed.emit(current, maximum)
	if current == 0:
		died.emit()
