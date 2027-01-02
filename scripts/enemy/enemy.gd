class_name Enemy
extends CharacterBody3D
## Melee chaser. The server simulates it; other peers smooth toward the synced fields.

const FLASH_COLOR := Color.WHITE
const FLASH_SECONDS := 0.2
const WINDUP_COLOR := Color(1.0, 0.65, 0.1)

@export var move_speed: float = 3.0
@export var turn_speed: float = 10.0

@export_group("Attack")
@export var attack_damage: int = 20
## A windup starts within this distance (meters).
@export var start_reach: float = 1.4
## The strike lands if the target is still within this distance (meters).
@export var strike_reach: float = 1.8
@export var windup_seconds: float = 0.5
@export var recovery_seconds: float = 0.8

## Set by the spawn function; identical on every peer and never reused.
var enemy_id: int = 0
## Server only. Null: chase in a straight line.
var navigator: MapNavigator

## Replicated by the MultiplayerSynchronizer (server writes, clients read).
var sync_position: Vector3 = Vector3.ZERO
var sync_yaw: float = 0.0
## Replicated on change; tints the body while a strike is coming.
var sync_windup: bool = false:
	set(value):
		if sync_windup == value:
			return
		sync_windup = value
		_show_rest_color()

var _brain := EnemyBrain.new()
## The cat a windup was started on; it may be freed before the strike.
var _locked_target: Cat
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
	_brain.stop_distance = start_reach
	_brain.strike_reach = strike_reach
	_brain.windup_seconds = windup_seconds
	_brain.recovery_seconds = recovery_seconds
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
	if not health.is_alive():
		return
	var winding_up := _brain.state == EnemyBrain.State.WINDUP
	var target: Cat = null
	if not winding_up:
		target = _find_target()
	elif is_instance_valid(_locked_target) and _is_targetable(_locked_target):
		target = _locked_target

	var distance := INF
	var direction := Vector3.ZERO
	if target != null:
		var offset := CombatRules.flat_offset(position, target.sync_position)
		var facing := Vector3(offset.x, 0.0, offset.y).normalized()
		distance = offset.length()
		if _brain.wants_to_move(distance):
			if navigator != null:
				var step := CombatRules.flat_offset(position, navigator.next_waypoint(position, target.sync_position))
				facing = Vector3(step.x, 0.0, step.y).normalized()
			direction = facing
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), turn_speed * delta)

	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()

	sync_position = position
	sync_yaw = rotation.y

	if _brain.tick(delta, distance):
		target.health.take_damage(attack_damage)
	if not winding_up:
		_locked_target = target
	sync_windup = _brain.state == EnemyBrain.State.WINDUP


func _is_targetable(cat: Cat) -> bool:
	return not cat.is_queued_for_deletion() and cat.health.is_alive()


## Nearest living cat, or null when there is none.
func _find_target() -> Cat:
	var nearest: Cat = null
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group("cats"):
		var cat := node as Cat
		if not _is_targetable(cat):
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
	_flash.tween_property(_material, "albedo_color", _rest_color(), FLASH_SECONDS)


func _rest_color() -> Color:
	return WINDUP_COLOR if sync_windup else _base_color


func _show_rest_color() -> void:
	if _material == null:
		return
	if _flash != null:
		_flash.kill()
	_material.albedo_color = _rest_color()
