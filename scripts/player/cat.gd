class_name Cat
extends CharacterBody3D
## Gray-box cat controller: camera-relative WASD movement on an isometric view.
## The owning peer simulates the cat; remote copies smooth toward the synced fields.

## Muted fur colors, one per player slot (MAX_PLAYERS = 6); indices wrap with modulo.
const FUR_PALETTE: Array[Color] = [
	Color(0.55, 0.30, 0.12), # rust ginger
	Color(0.30, 0.32, 0.36), # slate gray
	Color(0.62, 0.55, 0.42), # ash tan
	Color(0.14, 0.13, 0.15), # soot black
	Color(0.45, 0.20, 0.20), # dried blood
	Color(0.25, 0.36, 0.28), # moss green
]
const FUR_ROUGHNESS := 0.9
const FLASH_COLOR := Color.WHITE
const FLASH_SECONDS := 0.2

## Set by the spawn function before the cat enters the tree; identical on every peer.
var color_index: int = 0
## Where this cat respawns; set by the spawn function.
var spawn_position: Vector3 = Vector3.ZERO

@export var move_speed: float = 5.0
@export var acceleration: float = 30.0
@export var turn_speed: float = 12.0
## Yaw of the isometric camera in degrees; movement input is rotated by it.
@export var camera_yaw_degrees: float = 45.0

@export_group("Combat")
@export var max_health: int = 100
@export var attack_damage: int = 25
@export var attack_reach: float = 1.8
## Half of the swing arc, checked on the attacker's peer only.
@export var attack_half_angle_degrees: float = 60.0
@export var attack_cooldown: float = 0.4
## How early the server accepts a swing, to absorb network jitter (seconds).
@export var cooldown_tolerance: float = 0.15
## Extra reach the server grants for latency (meters).
@export var range_tolerance: float = 1.5

## Which life this is, counted from spawn; assigned by the server on respawn.
var life: int = 0
## Last accepted position; it travels inside sync_life_position.
var sync_position: Vector3 = Vector3.ZERO
## Replicated by the MultiplayerSynchronizer (owner writes, remotes read).
var sync_yaw: float = 0.0
## Replicated position (xyz) tagged with its life (w), as one value so they cannot
## arrive apart. A position from another life is dropped. Replicate it ALWAYS: one
## dropped while the respawn is still in flight has to be sent again.
var sync_life_position: Vector4:
	get:
		return Vector4(sync_position.x, sync_position.y, sync_position.z, life)
	set(value):
		if value.w == float(life):
			sync_position = Vector3(value.x, value.y, value.z)

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _is_owner: bool = true
## Separate instances: on the host the owner and the server checks run on the same node.
var _swing_cooldown := SwingCooldown.new()
var _server_cooldown := SwingCooldown.new()
var _fur: StandardMaterial3D
var _fur_color: Color
var _flash: Tween
## Health at the last change, to tell damage from healing.
var _last_health: int

@onready var health: Health = $Health
@onready var _visuals: CatVisuals = $Visual
## The scene's layer, dropped while dead.
@onready var _alive_layer: int = collision_layer


func _ready() -> void:
	_is_owner = is_multiplayer_authority()
	sync_position = position
	sync_yaw = rotation.y
	add_to_group("cats")
	_swing_cooldown.duration = attack_cooldown
	_server_cooldown.duration = attack_cooldown
	_apply_fur_color()
	_last_health = health.current
	health.changed.connect(_on_health_changed)


## The scene's fur material is a shared sub-resource, so each cat gets its own
## material via material_override to keep colors from bleeding across cats.
func _apply_fur_color() -> void:
	_fur = StandardMaterial3D.new()
	_fur_color = FUR_PALETTE[posmod(color_index, FUR_PALETTE.size())]
	_fur.albedo_color = _fur_color
	_fur.roughness = FUR_ROUGHNESS
	for node in find_children("*", "MeshInstance3D", true, false):
		if not node.is_in_group("no_fur"):
			(node as MeshInstance3D).material_override = _fur


## Starts the next life at the given place. Called on every peer, so no peer keeps
## using the death position.
func respawn_at(new_position: Vector3, new_life: int) -> void:
	life = new_life
	position = new_position
	sync_position = new_position
	velocity = Vector3.ZERO
	health.restore()


## Lays a dead cat down and lets others walk through it. Bodies scan by mask, so
## clearing the layer is enough. Flashes on damage only, not on a heal or a restore.
func _on_health_changed(current: int, _maximum: int) -> void:
	var dead := current <= 0
	_visuals.set_down(dead)
	collision_layer = 0 if dead else _alive_layer
	var damaged := current < _last_health
	_last_health = current
	if not damaged:
		return
	if _flash != null:
		_flash.kill()
	_fur.albedo_color = FLASH_COLOR
	_flash = create_tween()
	_flash.tween_property(_fur, "albedo_color", _fur_color, FLASH_SECONDS)


func _physics_process(delta: float) -> void:
	if _is_owner:
		_simulate_owner(delta)
	else:
		RemoteSmoothing.apply(self, sync_position, sync_yaw, delta)


func _unhandled_input(event: InputEvent) -> void:
	if _is_owner and event.is_action_pressed("attack"):
		try_attack()


## Owner only: swings if off cooldown and reports the targets this peer sees in the arc.
func try_attack() -> void:
	if not health.is_alive() or not _swing_cooldown.try_use(_now()):
		return
	var half_angle := deg_to_rad(attack_half_angle_degrees)
	var target_ids := PackedInt32Array()
	for target in _sword_targets():
		if CombatRules.is_in_arc(position, rotation.y, target.position, attack_reach, half_angle):
			target_ids.append(_hit_id(target))
	_swing.rpc(target_ids)


@rpc("authority", "call_local", "reliable")
func _swing(target_ids: PackedInt32Array) -> void:
	if not health.is_alive():
		return
	_visuals.play_swing()
	if multiplayer.is_server():
		_resolve_hits(target_ids)


## Server only. Walks the targets, so repeated ids cannot stack damage.
## The arc is not re-checked, and sync_position is owner-written (trusted).
func _resolve_hits(target_ids: PackedInt32Array) -> void:
	if not _server_cooldown.try_use(_now(), cooldown_tolerance):
		return
	for target in _sword_targets():
		if _hit_id(target) not in target_ids:
			continue
		if CombatRules.is_in_reach(sync_position, target.position, attack_reach + range_tolerance):
			(target.get_node("Health") as Health).take_damage(attack_damage)


## Everything the sword can damage. An array, not a lookup by id, which could drop a target.
func _sword_targets() -> Array[Node3D]:
	var targets: Array[Node3D] = []
	targets.assign(get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("generators"))
	return targets


## The id a swing reports for a target: enemy ids are 0 or more, generator ids negative.
static func _hit_id(target: Node3D) -> int:
	if target is Enemy:
		return (target as Enemy).enemy_id
	return (target as EnemyGenerator).hit_id


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _simulate_owner(delta: float) -> void:
	if not health.is_alive():
		velocity = Vector3.ZERO
		return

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
