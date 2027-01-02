class_name MapBuilder
## Turns a MapLayout into floor, walls and spawn markers.

## Low enough to see cats behind a wall on the camera side.
const WALL_HEIGHT := 1.5
const FLOOR_THICKNESS := 1.0
const STONE_COLOR := Color(0.16, 0.15, 0.16)
const STONE_ROUGHNESS := 0.95


## Tile rects covering each wall tile exactly once: every run grows right, then down.
static func wall_rects(layout: MapLayout) -> Array[Rect2i]:
	var rects: Array[Rect2i] = []
	var covered := {}
	var free_wall := func(tile: Vector2i) -> bool:
		return not layout.is_walkable(tile) and not covered.has(tile)
	for y in layout.size.y:
		for x in layout.size.x:
			if not free_wall.call(Vector2i(x, y)):
				continue
			var end := Vector2i(x + 1, y + 1)
			while end.x < layout.size.x and free_wall.call(Vector2i(end.x, y)):
				end.x += 1
			while end.y < layout.size.y and range(x, end.x).all(func(column: int) -> bool:
					return free_wall.call(Vector2i(column, end.y))):
				end.y += 1
			var rect := Rect2i(x, y, end.x - x, end.y - y)
			for row in range(rect.position.y, rect.end.y):
				for column in range(rect.position.x, rect.end.x):
					covered[Vector2i(column, row)] = true
			rects.append(rect)
	return rects


static func build(layout: MapLayout, geometry: Node3D, cats: Node3D, enemies: Node3D) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = STONE_COLOR
	stone.roughness = STONE_ROUGHNESS

	var map_size := Vector2(layout.size) * MapLayout.TILE_SIZE
	_add_box(_add_body(geometry, "Floor"), stone, Vector3(0, -FLOOR_THICKNESS / 2.0, 0),
			Vector3(map_size.x, FLOOR_THICKNESS, map_size.y))

	# One body for all walls: fewer nodes, and fewer seams to snag on.
	var walls := _add_body(geometry, "Walls")
	for rect in wall_rects(layout):
		var center := (layout.cell_to_world(rect.position) + layout.cell_to_world(rect.end - Vector2i.ONE)) / 2.0
		var size := Vector2(rect.size) * MapLayout.TILE_SIZE
		_add_box(walls, stone, center + Vector3(0, WALL_HEIGHT / 2.0, 0), Vector3(size.x, WALL_HEIGHT, size.y))

	_add_markers(layout, layout.cat_spawns, cats)
	_add_markers(layout, layout.enemy_spawns, enemies)


static func _add_body(parent: Node3D, body_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	parent.add_child(body)
	return body


static func _add_box(body: StaticBody3D, material: Material, position: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = position
	body.add_child(collision)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = position
	body.add_child(visual)


static func _add_markers(layout: MapLayout, tiles: Array[Vector2i], parent: Node3D) -> void:
	for tile in tiles:
		var marker := Marker3D.new()
		marker.position = layout.cell_to_world(tile)
		parent.add_child(marker)
