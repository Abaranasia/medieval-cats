extends GutTest
## Map data: tile queries on a hand-made layout, then the generator's guarantees over many seeds.


## 4x3 grid with floor at (1,1), (2,1) and (1,2).
func _small_layout() -> MapLayout:
	var layout := MapLayout.new(Vector2i(4, 3))
	for tile: Vector2i in [Vector2i(1, 2), Vector2i(2, 1), Vector2i(1, 1)]:
		layout.tiles[tile.y * 4 + tile.x] = 1
	return layout


func test_tiles_and_world_positions_round_trip_around_the_origin() -> void:
	var layout := _small_layout()
	assert_eq(layout.cell_to_world(Vector2i(0, 0)), Vector3(-3, 0, -2))
	assert_eq(layout.cell_to_world(Vector2i(3, 2)), Vector3(3, 0, 2))
	for y in 3:
		for x in 4:
			var center := layout.cell_to_world(Vector2i(x, y))
			assert_eq(layout.world_to_cell(center + Vector3(0.9, 5, -0.9)), Vector2i(x, y))


func test_only_floor_is_walkable() -> void:
	var layout := _small_layout()
	assert_true(layout.is_walkable(Vector2i(2, 1)))
	assert_false(layout.is_walkable(Vector2i(0, 1)), "wall")
	for outside: Vector2i in [Vector2i(-1, 1), Vector2i(4, 1), Vector2i(1, -1), Vector2i(1, 3), Vector2i(5, 0)]:
		assert_false(layout.is_walkable(outside), str(outside))
	assert_false(layout.is_walkable(layout.world_to_cell(Vector3(-4.5, 0, 0))), "world point off the map")


func test_walkable_cells_are_listed_row_major() -> void:
	var expected: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]
	assert_eq(_small_layout().walkable_cells(), expected)


const SEED_COUNT := 200
const ORTHOGONAL: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const AROUND: Array[Vector2i] = [
	Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1),
]


## Seeds whose map does not satisfy `holds`.
func _seeds_failing(holds: Callable) -> Array[int]:
	var failing: Array[int] = []
	for map_seed in SEED_COUNT:
		if not holds.call(MapGenerator.generate(map_seed)):
			failing.append(map_seed)
	return failing


## Every tile connected to `start` through `tiles`.
func _group(start: Vector2i, tiles: Dictionary, steps: Array[Vector2i]) -> Dictionary:
	var seen := {start: true}
	var pending: Array[Vector2i] = [start]
	while not pending.is_empty():
		var tile: Vector2i = pending.pop_back()
		for step in steps:
			var next := tile + step
			if tiles.has(next) and not seen.has(next):
				seen[next] = true
				pending.append(next)
	return seen


func _is_open(layout: MapLayout, rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if not layout.is_walkable(Vector2i(x, y)):
				return false
	return true


func _has_solid_border(layout: MapLayout) -> bool:
	var inner := Rect2i(Vector2i.ONE, layout.size - Vector2i(2, 2))
	var cells := layout.walkable_cells()
	return not cells.is_empty() and cells.all(func(tile: Vector2i) -> bool: return inner.has_point(tile))


func _is_connected(layout: MapLayout) -> bool:
	var floor_tiles := {}
	for tile in layout.walkable_cells():
		floor_tiles[tile] = true
	if floor_tiles.is_empty():
		return false
	return _group(floor_tiles.keys()[0], floor_tiles, ORTHOGONAL).size() == floor_tiles.size()


## Every floor tile belongs to a 2x2 block of floor, so nothing is narrower than 4 m.
func _is_wide(layout: MapLayout) -> bool:
	var cells := layout.walkable_cells()
	return not cells.is_empty() and cells.all(func(tile: Vector2i) -> bool:
		for offset: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.UP, -Vector2i.ONE]:
			if _is_open(layout, Rect2i(tile + offset, Vector2i(2, 2))):
				return true
		return false)


## Three separate open 10x10 m rooms, the first one in a corner.
func _has_rooms(layout: MapLayout) -> bool:
	var rooms := layout.rooms
	if rooms.size() != 3:
		return false
	for i in rooms.size():
		if rooms[i].size != Vector2i(5, 5) or not _is_open(layout, rooms[i]):
			return false
		for j in i:
			if rooms[i].intersects(rooms[j]):
				return false
	var start := rooms[0].position
	return (start.x == 1 or start.x == 19) and (start.y == 1 or start.y == 19)


## Wall groups (8-way) that do not reach the border: each one can be walked around.
func _loop_count(layout: MapLayout) -> int:
	var walls := {}
	for y in layout.size.y:
		for x in layout.size.x:
			if not layout.is_walkable(Vector2i(x, y)):
				walls[Vector2i(x, y)] = true
	var count := 0
	while not walls.is_empty():
		var inside := true
		for tile: Vector2i in _group(walls.keys()[0], walls, AROUND):
			walls.erase(tile)
			if tile.x == 0 or tile.y == 0 or tile.x == layout.size.x - 1 or tile.y == layout.size.y - 1:
				inside = false
		count += int(inside)
	return count


func test_every_map_is_25_tiles_square_with_a_solid_border() -> void:
	assert_eq(_seeds_failing(func(layout: MapLayout) -> bool:
		return layout.size == Vector2i(25, 25) and _has_solid_border(layout)), [] as Array[int])


func test_every_floor_tile_is_reachable() -> void:
	assert_eq(_seeds_failing(_is_connected), [] as Array[int])


func test_corridors_are_at_least_two_tiles_wide() -> void:
	assert_eq(_seeds_failing(_is_wide), [] as Array[int])


func test_every_map_has_a_corner_start_room_and_two_more_rooms() -> void:
	assert_eq(_seeds_failing(_has_rooms), [] as Array[int])


func test_every_map_has_at_least_three_loops() -> void:
	assert_eq(_seeds_failing(func(layout: MapLayout) -> bool: return _loop_count(layout) >= 3), [] as Array[int])


func test_the_same_seed_repeats_the_map_whatever_the_global_rng_does() -> void:
	seed(1)
	var first := MapGenerator.generate(42)
	seed(2)
	randi()
	var second := MapGenerator.generate(42)
	assert_false(first.walkable_cells().is_empty())
	assert_eq(second.tiles, first.tiles)
	assert_eq(second.rooms, first.rooms)
	randomize()


func test_different_seeds_give_different_maps() -> void:
	var maps := {}
	for map_seed in range(1, 21):
		maps[MapGenerator.generate(map_seed).tiles] = true
	assert_gt(maps.size(), 1)


## Recorded value: a failure means existing seeds now give other maps (generator or engine RNG change).
func test_seed_1_keeps_its_golden_checksum() -> void:
	assert_eq(hash(MapGenerator.generate(1).tiles), 1866012420)
