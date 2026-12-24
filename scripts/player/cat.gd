class_name Cat
extends CharacterBody3D
## Gray-box cat controller: camera-relative WASD movement on an isometric view.

@export var move_speed: float = 5.0
@export var acceleration: float = 30.0
@export var turn_speed: float = 12.0
## Yaw of the isometric camera in degrees; movement input is rotated by it.
@export var camera_yaw_degrees: float = 45.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _physics_process(delta: float) -> void:
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, deg_to_rad(camera_yaw_degrees))

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * move_speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta

	if direction.length_squared() > 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), turn_speed * delta)

	move_and_slide()
