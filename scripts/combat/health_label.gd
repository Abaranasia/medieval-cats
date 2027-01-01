class_name HealthLabel
extends Label3D
## Shows the current health of the sibling Health node; never assumes a maximum.

@onready var _health: Health = $"../Health"


func _ready() -> void:
	_health.changed.connect(_on_health_changed)
	text = str(_health.current)


func _on_health_changed(current: int, _maximum: int) -> void:
	text = str(current)
