class_name CameraRig
extends Node3D
## Smoothly follows a target; the Camera3D is a child of this rig.

@export var target: Node3D
@export var follow_speed: float = 6.0


func _process(delta: float) -> void:
	if target == null:
		return
	var weight: float = 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(target.global_position, weight)


## Binds a new target at runtime: snaps to it, then smooths as usual.
func follow(new_target: Node3D) -> void:
	target = new_target
	global_position = new_target.global_position
