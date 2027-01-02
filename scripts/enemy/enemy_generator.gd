class_name EnemyGenerator
extends StaticBody3D
## Destructible enemy source. Health is server-owned; every peer derives the rest from it.

const FLASH_COLOR := Color.WHITE
const FLASH_SECONDS := 0.2

@export var max_health: int = 150

## Which site this is; set by the level, identical on every peer.
var index: int = 0
var health: Health
## Never collides with an enemy id, which is 0 or more.
var hit_id: int:
	get:
		return -1 - index

var _material: StandardMaterial3D
var _base_color: Color
var _flash: Tween


## Runs before the children are ready, so the label starts with the full value.
func _enter_tree() -> void:
	if health != null:
		return
	health = $Health
	health.setup(max_health)


func _ready() -> void:
	add_to_group("generators")
	# Own copy, so one generator flashing does not flash them all.
	var body: MeshInstance3D = $Body
	_material = body.material_override.duplicate()
	body.material_override = _material
	_base_color = _material.albedo_color
	health.changed.connect(_on_health_changed)


## A destroyed generator stays in place, so paths stay valid, but blocks and shows nothing live.
func _on_health_changed(current: int, _maximum: int) -> void:
	var alive := current > 0
	collision_layer = 2 if alive else 0
	($Glow as Node3D).visible = alive
	($HealthLabel as Node3D).visible = alive
	if _flash != null:
		_flash.kill()
	_material.albedo_color = FLASH_COLOR
	_flash = create_tween()
	_flash.tween_property(_material, "albedo_color", _base_color, FLASH_SECONDS)
