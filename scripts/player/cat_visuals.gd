class_name CatVisuals
extends Node3D
## Procedural walk animation for the biped gray-box cat.
## Rotates hip/shoulder/tail pivots from the parent body's horizontal speed.
## Pivots swing around the local X axis (the cat faces +Z).

## Centers the body lying on its side and rests the lower arm on the floor.
const DOWN_OFFSET := Vector3(-0.7, 0.34, 0.0)
const DOWN_ROLL := -PI / 2.0

## Horizontal speed (m/s) at which the walk cycle reaches full amplitude.
@export var reference_speed: float = 5.0
## Walk cycle frequency in cycles per second at reference speed.
@export var stride_frequency: float = 2.2
## Peak leg swing in degrees at reference speed.
@export_range(0.0, 90.0, 0.5) var leg_swing_degrees: float = 40.0
## Peak arm swing in degrees; arms swing opposite to the legs.
@export_range(0.0, 90.0, 0.5) var arm_swing_degrees: float = 30.0
## Peak vertical body bob in meters at reference speed.
@export var bob_height: float = 0.04
## Peak tail sway (yaw) in degrees while walking.
@export_range(0.0, 60.0, 0.5) var tail_sway_degrees: float = 20.0
## Small tail sway kept while idle, in degrees.
@export_range(0.0, 30.0, 0.5) var idle_tail_sway_degrees: float = 4.0
## Idle tail sway frequency in cycles per second.
@export var idle_tail_frequency: float = 0.5
## How quickly the walk intensity eases toward its target (higher = snappier).
@export var blend_speed: float = 10.0
## Sword swing duration in seconds.
@export var swing_duration: float = 0.25
## Sword arm pitch at the start and end of a swing, in degrees (negative is forward).
@export var swing_from_degrees: float = -160.0
@export var swing_to_degrees: float = -20.0

var _phase: float = 0.0
var _idle_time: float = 0.0
var _intensity: float = 0.0
var _swing_left: float = 0.0
var _down: bool = false

@onready var _body: CharacterBody3D = get_parent() as CharacterBody3D
@onready var _hip_left: Node3D = $HipLeft
@onready var _hip_right: Node3D = $HipRight
@onready var _shoulder_left: Node3D = $ShoulderLeft
@onready var _shoulder_right: Node3D = $ShoulderRight
@onready var _tail_pivot: Node3D = $TailPivot


func play_swing() -> void:
	_swing_left = swing_duration


func is_swinging() -> bool:
	return _swing_left > 0.0


## Snaps to the corpse pose, limbs as they are, or back to standing.
func set_down(down: bool) -> void:
	_down = down
	rotation.z = DOWN_ROLL if down else 0.0
	position = DOWN_OFFSET if down else Vector3.ZERO
	if down:
		_swing_left = 0.0


func _process(delta: float) -> void:
	if _down:
		return
	var speed: float = Vector2(_body.velocity.x, _body.velocity.z).length()
	var target: float = clampf(speed / reference_speed, 0.0, 1.0)
	_intensity = lerpf(_intensity, target, 1.0 - exp(-blend_speed * delta))

	# Phase advances with speed so strides stay in step with ground travel.
	_phase = fposmod(_phase + TAU * stride_frequency * target * delta, TAU)
	_idle_time += delta

	var swing: float = sin(_phase) * _intensity
	_hip_left.rotation.x = deg_to_rad(leg_swing_degrees) * swing
	_hip_right.rotation.x = -deg_to_rad(leg_swing_degrees) * swing
	# Each arm swings opposite to the leg on the same side.
	_shoulder_left.rotation.x = -deg_to_rad(arm_swing_degrees) * swing
	_shoulder_right.rotation.x = deg_to_rad(arm_swing_degrees) * swing

	# The swing overrides the sword arm's walk rotation while it lasts.
	if is_swinging():
		var progress: float = 1.0 - _swing_left / swing_duration
		_shoulder_right.rotation.x = deg_to_rad(lerpf(swing_from_degrees, swing_to_degrees, progress))
		_swing_left -= delta

	# Two bobs per stride (one per footfall).
	position.y = absf(sin(_phase)) * bob_height * _intensity

	var idle_sway: float = sin(_idle_time * TAU * idle_tail_frequency) * deg_to_rad(idle_tail_sway_degrees)
	var walk_sway: float = sin(_phase + PI * 0.5) * deg_to_rad(tail_sway_degrees) * _intensity
	_tail_pivot.rotation.y = idle_sway * (1.0 - _intensity) + walk_sway
