class_name Labyrinth
extends Node3D
## Level root: builds the map of one seed into the scene.

## Seed used when the level is opened outside a game.
@export var standalone_seed: int = 1

var layout: MapLayout


## Runs before any child is ready, so the spawners find their markers already there.
func _enter_tree() -> void:
	if layout != null:
		return
	layout = MapGenerator.generate(standalone_seed)
	MapBuilder.build(layout, $Geometry, $SpawnPoints, $EnemySpawnPoints)
	print("[map] ", describe())


## Two windows on the same map report the same line.
func describe() -> String:
	return "seed %d, checksum %d" % [standalone_seed, hash(layout.tiles)]
