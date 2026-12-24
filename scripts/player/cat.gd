class_name Cat
extends CharacterBody3D
## Gray-box cat controller: camera-relative WASD movement on an isometric view.
## The owning peer simulates the cat; remote copies smooth toward the synced fields.

## Remote copies snap instead of smoothing beyond this distance (meters).
const SNAP_DISTANCE := 3.0
const REMOTE_SMOOTHING := 15.0

@export var move_speed: float = 5.0
@export var acceleration: float = 30.0
@export var turn_speed: float = 12.0
## Yaw of the isometric camera in degrees; movement input is rotated by it.
@export var camera_yaw_degrees: float = 45.0

## Replicated by the MultiplayerSynchronizer (owner writes, remotes read).
var sync_position: Vector3 = Vector3.ZERO
var sync_yaw: float = 0.0

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _is_owner: bool = true


func _ready() -> void:
	_is_owner = is_multiplayer_authority()
	sync_position = position
	sync_yaw = rotation.y


func _physics_process(delta: float) -> void:
	if _is_owner:
		_simulate_owner(delta)
	else:
		_smooth_remote(delta)


func _simulate_owner(delta: float) -> void:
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

	sync_position = position
	sync_yaw = rotation.y


func _smooth_remote(delta: float) -> void:
	if position.distance_to(sync_position) > SNAP_DISTANCE:
		position = sync_position
		rotation.y = sync_yaw
		return
	var weight: float = 1.0 - exp(-REMOTE_SMOOTHING * delta)
	position = position.lerp(sync_position, weight)
	rotation.y = lerp_angle(rotation.y, sync_yaw, weight)
