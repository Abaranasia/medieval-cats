class_name Labyrinth
extends Node3D
## Level root: builds the map of one seed into the scene.

## Seed used when the level is opened outside a game.
@export var standalone_seed: int = 1

var layout: MapLayout
## The seed the map was built from.
var map_seed: int


## Runs before any child is ready, so the spawners find their markers already there.
func _enter_tree() -> void:
	if layout != null:
		return
	var offline := NetworkManager.state == NetworkManager.State.OFFLINE
	map_seed = standalone_seed if offline else NetworkManager.map_seed
	layout = MapGenerator.generate(map_seed)
	MapBuilder.build(layout, $Geometry, $SpawnPoints, $EnemySpawnPoints)
	if multiplayer.is_server():
		($EnemySpawner as EnemySpawner).navigator = MapNavigator.new(layout)
	print("[map] ", describe())


## Two windows on the same map report the same line.
func describe() -> String:
	return "seed %d, checksum %d" % [map_seed, hash(layout.tiles)]
