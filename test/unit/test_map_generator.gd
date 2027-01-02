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


## One hash of what `read` returns for every seed.
func _checksum(read: Callable) -> int:
	var values := []
	for map_seed in SEED_COUNT:
		values.append(read.call(MapGenerator.generate(map_seed)))
	return hash(values)


## Recorded before generator sites existed: placing them must not change these.
func test_mazes_and_cat_spawns_keep_their_golden_checksum() -> void:
	assert_eq(_checksum(func(layout: MapLayout) -> Array: return [layout.tiles, layout.cat_spawns]), 35591902)


## Recorded while maps still had enemy spawns: removing those must not move the sites.
func test_generator_sites_keep_their_golden_checksum() -> void:
	assert_eq(_checksum(func(layout: MapLayout) -> Array: return layout.generator_sites), 1361736290)


func test_maps_have_no_separate_enemy_spawns() -> void:
	assert_false("enemy_spawns" in MapGenerator.generate(3))


func test_distances_count_four_way_steps_and_mark_unreachable_tiles() -> void:
	var layout := _small_layout()
	var steps := layout.distances_from(Vector2i(2, 1))
	assert_eq(steps, PackedInt32Array([
		-1, -1, -1, -1,
		-1, 1, 0, -1,
		-1, 2, -1, -1,
	]))
	assert_eq(layout.distances_from(Vector2i(0, 0)).count(-1), 12, "from a wall")


func _has_cat_spawns(layout: MapLayout) -> bool:
	var spawns := layout.cat_spawns
	if spawns.size() != 6:
		return false
	for i in spawns.size():
		if not layout.rooms[0].has_point(spawns[i]) or not layout.is_walkable(spawns[i]):
			return false
		for j in i:
			if layout.cell_to_world(spawns[i]).distance_to(layout.cell_to_world(spawns[j])) < 4.0:
				return false
	return true


func test_every_map_has_six_cat_spawns_four_meters_apart_in_the_start_room() -> void:
	assert_eq(_seeds_failing(_has_cat_spawns), [] as Array[int])


func test_the_same_seed_repeats_the_cat_spawns() -> void:
	var first := MapGenerator.generate(42)
	randi()
	assert_eq(first.cat_spawns.size(), 6)
	assert_eq(MapGenerator.generate(42).cat_spawns, first.cat_spawns)


## D is the walking distance from the start room's center to the farthest floor tile.
## Sites are at least D / 3 steps away and 8 steps apart.
func _has_generator_sites(layout: MapLayout) -> bool:
	var sites := layout.generator_sites
	if sites.size() != 4:
		return false
	var from_start := layout.distances_from(layout.rooms[0].get_center())
	var farthest := Array(from_start).max() as int
	for i in sites.size():
		var tile := sites[i]
		if not layout.is_walkable(tile) or layout.rooms[0].has_point(tile):
			return false
		if from_start[tile.y * layout.size.x + tile.x] * 3 < farthest:
			return false
		var from_site := layout.distances_from(tile)
		for j in i:
			if from_site[sites[j].y * layout.size.x + sites[j].x] < 8:
				return false
	return true


func test_every_map_has_four_spread_generator_sites_outside_the_start_room() -> void:
	assert_eq(_seeds_failing(_has_generator_sites), [] as Array[int])


func test_generator_sites_never_cut_the_floor() -> void:
	assert_eq(_seeds_failing(func(layout: MapLayout) -> bool:
		var floor_tiles := {}
		for tile in layout.walkable_cells():
			floor_tiles[tile] = true
		for site in layout.generator_sites:
			floor_tiles.erase(site)
		return layout.generator_sites.size() == 4 \
				and _group(floor_tiles.keys()[0], floor_tiles, ORTHOGONAL).size() == floor_tiles.size()
	), [] as Array[int])


func test_the_same_seed_repeats_the_generator_sites_whatever_the_global_rng_does() -> void:
	seed(1)
	var first := MapGenerator.generate(42)
	seed(2)
	randi()
	var second := MapGenerator.generate(42)
	assert_eq(first.generator_sites.size(), 4)
	assert_eq(second.generator_sites, first.generator_sites)
	assert_ne(MapGenerator.generate(43).generator_sites, first.generator_sites)
	randomize()


## One straight corridor of 37 tiles (D = 36): the only valid picks are 12, 20, 28 and 36 steps
## away, which random choice rarely finds, so the shortest-path fallback has to provide them.
func test_generator_sites_fall_back_to_the_path_to_the_farthest_tile() -> void:
	var layout := MapLayout.new(Vector2i(39, 3))
	for x in range(1, 38):
		layout.tiles[39 + x] = 1
	layout.rooms = [Rect2i(1, 1, 1, 1)]
	var rng := RandomNumberGenerator.new()
	for rng_seed in 20:
		rng.seed = rng_seed
		var columns := MapGenerator._pick_far_tiles(layout, rng, 4, 8, 3).map(
				func(tile: Vector2i) -> int: return tile.x)
		columns.sort()
		assert_eq(columns, [13, 21, 29, 37], "rng seed %d" % rng_seed)


func test_generator_sites_repeat_across_100_seeds() -> void:
	var differing: Array[int] = []
	for map_seed in 100:
		var first := MapGenerator.generate(map_seed).generator_sites
		randi()
		if first.size() != 4 or MapGenerator.generate(map_seed).generator_sites != first:
			differing.append(map_seed)
	assert_eq(differing, [] as Array[int])


func _has_healing_sites(layout: MapLayout) -> bool:
	var sites := layout.healing_sites
	if sites.size() != 4:
		return false
	for i in sites.size():
		var tile := sites[i]
		if not layout.is_walkable(tile) or layout.rooms[0].has_point(tile) or tile in layout.generator_sites:
			return false
		var from_site := layout.distances_from(tile)
		for j in i:
			if from_site[sites[j].y * layout.size.x + sites[j].x] < 8:
				return false
	return true


func test_every_map_has_four_spread_healing_sites_off_the_start_room_and_generators() -> void:
	assert_eq(_seeds_failing(_has_healing_sites), [] as Array[int])


## One pick rules out at most 113 tiles, so 356 candidates can never run out before the fourth.
func test_every_map_leaves_enough_healing_candidates_for_four_picks() -> void:
	assert_eq(_seeds_failing(func(layout: MapLayout) -> bool:
		return layout.walkable_cells().filter(func(tile: Vector2i) -> bool:
			return not layout.rooms[0].has_point(tile) and tile not in layout.generator_sites).size() >= 356
	), [] as Array[int])


func test_the_same_seed_repeats_the_healing_sites_whatever_the_global_rng_does() -> void:
	seed(1)
	var first := MapGenerator.generate(42)
	seed(2)
	randi()
	var second := MapGenerator.generate(42)
	assert_eq(first.healing_sites.size(), 4)
	assert_eq(second.healing_sites, first.healing_sites)
	assert_ne(MapGenerator.generate(43).healing_sites, first.healing_sites)
	randomize()
