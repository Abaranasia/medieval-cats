class_name RemoteSmoothing
## Eases a remote copy toward its synced position and yaw.

## Remote copies snap instead of smoothing beyond this distance (meters).
const SNAP_DISTANCE := 3.0
const RATE := 15.0


static func apply(body: Node3D, target_position: Vector3, target_yaw: float, delta: float) -> void:
	if body.position.distance_to(target_position) > SNAP_DISTANCE:
		body.position = target_position
		body.rotation.y = target_yaw
		return
	var weight: float = 1.0 - exp(-RATE * delta)
	body.position = body.position.lerp(target_position, weight)
	body.rotation.y = lerp_angle(body.rotation.y, target_yaw, weight)
