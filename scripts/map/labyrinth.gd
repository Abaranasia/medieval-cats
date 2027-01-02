class_name Labyrinth
extends Node3D
## Level root: builds the map of one seed into the scene.

const GENERATOR_SCENE := preload("res://scenes/enemy/enemy_generator.tscn")
const PICKUP_SCENE := preload("res://scenes/pickups/healing_pickup.tscn")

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
	MapBuilder.build(layout, $Geometry, $SpawnPoints)
	_build_generators()
	_build_pickups()
	if multiplayer.is_server():
		($EnemySpawner as EnemySpawner).navigator = MapNavigator.new(layout)
	print("[map] ", describe())


## Every peer builds them itself: equal paths are all their Health RPCs need.
func _build_generators() -> void:
	for i in layout.generator_sites.size():
		var generator := GENERATOR_SCENE.instantiate() as EnemyGenerator
		generator.name = "Generator%d" % i
		generator.index = i
		generator.position = layout.cell_to_world(layout.generator_sites[i])
		$Generators.add_child(generator)


## Built like the generators: equal paths on every peer.
func _build_pickups() -> void:
	for i in layout.healing_sites.size():
		var pickup := PICKUP_SCENE.instantiate() as HealingPickup
		pickup.name = "Pickup%d" % i
		pickup.position = layout.cell_to_world(layout.healing_sites[i])
		$Pickups.add_child(pickup)


## Two windows on the same map report the same line.
func describe() -> String:
	return "seed %d, checksum %d" % [map_seed, hash(layout.tiles)]
