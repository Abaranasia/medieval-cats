extends GutTest
## Characterizes PlayerSpawner spawn positions and the arena's node wiring.

const ARENA_SCENE := preload("res://scenes/levels/test_arena.tscn")


func test_spawn_position_is_zero_without_spawn_points() -> void:
	var spawner: PlayerSpawner = autofree(PlayerSpawner.new())

	assert_eq(spawner._spawn_position(0), Vector3.ZERO)

	spawner.spawn_points = autofree(Node3D.new())
	assert_eq(spawner._spawn_position(0), Vector3.ZERO)


func test_spawn_position_follows_marker_order_and_wraps() -> void:
	var spawner: PlayerSpawner = autofree(PlayerSpawner.new())
	var points: Node3D = autofree(Node3D.new())
	for position: Vector3 in [Vector3(1, 0, 2), Vector3(3, 0, 4)]:
		var marker := Marker3D.new()
		marker.position = position
		points.add_child(marker)
	spawner.spawn_points = points

	assert_eq(spawner._spawn_position(0), Vector3(1, 0, 2))
	assert_eq(spawner._spawn_position(1), Vector3(3, 0, 4))
	assert_eq(spawner._spawn_position(2), Vector3(1, 0, 2))


func test_arena_wires_spawner_to_spawn_points_and_camera_rig() -> void:
	# Instantiated outside the tree, so no _ready() runs and nothing spawns.
	var arena: Node = autofree(ARENA_SCENE.instantiate())
	var spawner: PlayerSpawner = arena.get_node("PlayerSpawner")

	assert_eq(spawner.spawn_points, arena.get_node("SpawnPoints"))
	assert_eq(spawner.camera_rig, arena.get_node("CameraRig"))
	assert_eq(spawner.spawn_points.get_child_count(), NetworkManager.MAX_PLAYERS)
