class_name HealingPickup
extends Node3D
## Heals one hurt cat, then returns after a delay. The server decides; peers show availability.

@export var heal_amount: int = 40
## Seconds before a used pickup can be used again.
@export var return_delay: float = 20.0
## Collection distance on the ground plane, in meters. Inside the own tile, so not through walls.
@export var radius: float = 1.0

var available: bool = true

## Seconds left until a used pickup returns; server only.
var _remaining: float = 0.0


func _ready() -> void:
	# Asked once: after a disconnect a client looks like a server.
	set_physics_process(multiplayer.is_server())


## Checked every tick, not on entry: a cat hurt while standing here must heal too.
func _physics_process(delta: float) -> void:
	if not available:
		_remaining -= delta
		if _remaining > 0.0:
			return
		_set_available.rpc(true)
	var cat := _nearest_hurt_cat()
	if cat == null:
		return
	_remaining = return_delay
	_set_available.rpc(false)
	cat.health.heal(heal_amount)


## Null when none is in reach. A tie goes to the first in tree order.
func _nearest_hurt_cat() -> Cat:
	var nearest: Cat = null
	var best := INF
	for cat: Cat in get_tree().get_nodes_in_group("cats"):
		if cat.is_queued_for_deletion() or not cat.health.is_hurt():
			continue
		var distance := Vector2(cat.sync_position.x - position.x, cat.sync_position.z - position.z).length()
		if distance <= radius and distance < best:
			nearest = cat
			best = distance
	return nearest


@rpc("authority", "call_local", "reliable")
func _set_available(value: bool) -> void:
	available = value
	visible = value
