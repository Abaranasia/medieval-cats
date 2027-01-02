class_name LevelObjective
extends CanvasLayer
## Counts the generators left and announces victory. Every peer derives both from the
## replicated generator health, so nothing here crosses the network.

signal completed ## At most once, and only from a generator's death.

const COUNTER_TEXT := "Generators left: %d"

## Parent of the generators, filled before this node is ready.
@export var generators: Node3D

var _remaining: int = 0

@onready var _counter: Label = $Counter
@onready var _victory: Label = $Victory


func _ready() -> void:
	var found: Array[Node] = []
	if generators != null:
		found = generators.get_children()
	if found.is_empty():
		push_error("LevelObjective: there are no generators; the level cannot be won.")
		hide()
		return
	for generator: EnemyGenerator in found:
		generator.health.died.connect(_on_generator_destroyed)
	_remaining = found.size()
	_counter.text = COUNTER_TEXT % _remaining


## A generator dies once, so this runs once per generator.
func _on_generator_destroyed() -> void:
	_remaining -= 1
	_counter.text = COUNTER_TEXT % _remaining
	if _remaining == 0:
		_victory.show()
		completed.emit()
