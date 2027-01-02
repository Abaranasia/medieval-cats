class_name Enemy
extends CharacterBody3D
## Melee chaser. The server simulates it; other peers smooth toward the synced fields.

const FLASH_COLOR := Color.WHITE
const FLASH_SECONDS := 0.2

@export var move_speed: float = 3.0
@export var turn_speed: float = 10.0

## Set by the spawn function; identical on every peer and never reused.
var enemy_id: int = 0

## Replicated by the MultiplayerSynchronizer (server writes, clients read).
var sync_position: Vector3 = Vector3.ZERO
var sync_yaw: float = 0.0

var _brain := EnemyBrain.new()
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
## Cached: after a disconnect the offline peer would report this client as the server.
var _is_server: bool = false
var _material: StandardMaterial3D
var _base_color: Color
var _flash: Tween

@onready var health: Health = $Health


func _ready() -> void:
	add_to_group("enemies")
	_is_server = multiplayer.is_server()
	sync_position = position
	sync_yaw = rotation.y
	# Own copy, so one enemy flashing does not flash them all.
	var body: MeshInstance3D = $Body
	_material = body.material_override.duplicate()
	body.material_override = _material
	_base_color = _material.albedo_color
	health.changed.connect(_on_health_changed)


func _physics_process(delta: float) -> void:
	if _is_server:
		_simulate(delta)
	else:
		RemoteSmoothing.apply(self, sync_position, sync_yaw, delta)


func _simulate(delta: float) -> void:
	var target := _find_target()
	var direction := Vector3.ZERO
	if target != null:
		var offset := CombatRules.flat_offset(position, target.sync_position)
		var facing := Vector3(offset.x, 0.0, offset.y).normalized()
		if _brain.wants_to_move(offset.length()):
			direction = facing
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), turn_speed * delta)

	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()

	sync_position = position
	sync_yaw = rotation.y


## Nearest cat, or null when there is none.
func _find_target() -> Cat:
	var nearest: Cat = null
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group("cats"):
		var cat := node as Cat
		if cat.is_queued_for_deletion():
			continue
		var distance := CombatRules.flat_offset(position, cat.sync_position).length()
		if distance < nearest_distance:
			nearest = cat
			nearest_distance = distance
	return nearest


func _on_health_changed(_current: int, _maximum: int) -> void:
	if _flash != null:
		_flash.kill()
	_material.albedo_color = FLASH_COLOR
	_flash = create_tween()
	_flash.tween_property(_material, "albedo_color", _base_color, FLASH_SECONDS)
