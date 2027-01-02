extends GutTest
## Map geometry: merged wall rectangles, their collision shapes and the spawn markers.

const CAT_SCENE := preload("res://scenes/player/cat.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy/enemy.tscn")

var _geometry: Node3D
var _cats: Node3D
var _enemies: Node3D


## Builds into fresh parents inside the tree, so bodies can collide with the result.
func _build(layout: MapLayout) -> void:
	_geometry = add_child_autofree(Node3D.new())
	_cats = add_child_autofree(Node3D.new())
	_enemies = add_child_autofree(Node3D.new())
	MapBuilder.build(layout, _geometry, _cats, _enemies)


## Every wall shape as [center, size], in any order.
func _wall_boxes() -> Array:
	var boxes := []
	for node in _geometry.get_node("Walls").find_children("*", "CollisionShape3D", false, false):
		boxes.append([node.position, ((node as CollisionShape3D).shape as BoxShape3D).size])
	boxes.sort()
	return boxes


## Seeds whose rectangles do not cover every wall tile exactly once, or touch floor.
func test_wall_rects_cover_each_wall_tile_once_and_no_floor() -> void:
	var failing: Array[int] = []
	for map_seed in 50:
		var layout := MapGenerator.generate(map_seed)
		var covered := {}
		var total := 0
		for rect in MapBuilder.wall_rects(layout):
			for y in range(rect.position.y, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					covered[Vector2i(x, y)] = true
					total += 1
		var walls := layout.size.x * layout.size.y - layout.walkable_cells().size()
		if total != walls or covered.size() != walls \
				or covered.keys().any(func(tile: Vector2i) -> bool: return layout.is_walkable(tile)):
			failing.append(map_seed)
	assert_eq(failing, [] as Array[int])


func test_wall_rects_merge_neighbouring_tiles() -> void:
	# A 4x3 grid with one floor tile at (1,1).
	var layout := MapLayout.new(Vector2i(4, 3))
	layout.tiles[5] = 1
	var expected: Array[Rect2i] = [Rect2i(0, 0, 4, 1), Rect2i(0, 1, 1, 2), Rect2i(2, 1, 2, 2), Rect2i(1, 2, 1, 1)]

	assert_eq(MapBuilder.wall_rects(layout), expected)


func test_wall_shapes_match_the_rectangles_and_are_1_5_m_high() -> void:
	var layout := MapGenerator.generate(3)
	_build(layout)
	var expected := []
	for rect in MapBuilder.wall_rects(layout):
		var first := layout.cell_to_world(rect.position)
		var center := (first + layout.cell_to_world(rect.end - Vector2i.ONE)) / 2.0
		expected.append([Vector3(center.x, 0.75, center.z), Vector3(rect.size.x * 2.0, 1.5, rect.size.y * 2.0)])
	expected.sort()

	assert_false(expected.is_empty())
	assert_eq(_wall_boxes(), expected)


func test_floor_covers_the_map_with_its_top_at_ground_level() -> void:
	_build(MapLayout.new(Vector2i(4, 3)))
	var shape: CollisionShape3D = _geometry.get_node("Floor").find_children("*", "CollisionShape3D", false, false)[0]
	var size := (shape.shape as BoxShape3D).size

	assert_eq(Vector2(size.x, size.z), Vector2(8, 6))
	assert_eq(shape.global_position.y + size.y / 2.0, 0.0)


func test_markers_follow_the_spawn_tiles() -> void:
	var layout := MapGenerator.generate(3)
	_build(layout)
	var positions := func(parent: Node3D) -> Array:
		return parent.get_children().map(func(marker: Marker3D) -> Vector3: return marker.position)

	assert_eq(positions.call(_cats), layout.cat_spawns.map(layout.cell_to_world))
	assert_eq(positions.call(_enemies), layout.enemy_spawns.map(layout.cell_to_world))
	assert_eq(_cats.get_child_count(), 6)
	assert_eq(_enemies.get_child_count(), 3)


func test_a_cat_and_an_enemy_moving_into_a_wall_stop() -> void:
	# A single floor tile walled in: its center is the origin, its walls 1 m away.
	var layout := MapLayout.new(Vector2i(3, 3))
	layout.tiles[4] = 1
	_build(layout)
	for scene: PackedScene in [CAT_SCENE, ENEMY_SCENE]:
		var body: CharacterBody3D = add_child_autofree(scene.instantiate())
		body.set_physics_process(false)
		body.position = Vector3(0, 0.05, 0)
		await wait_physics_frames(2)

		var hit := body.move_and_collide(Vector3(3, 0, 0))

		assert_not_null(hit, scene.resource_path)
		assert_between(body.position.x, 0.5, 0.75, scene.resource_path)
		body.position = Vector3(0, -20, 0)
