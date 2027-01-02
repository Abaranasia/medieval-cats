class_name MapGenerator
## Seeded labyrinth: 8x8 maze cells of 2x2 floor tiles with 1-tile walls.
## Every step draws from one private RNG, so changing the order of draws changes the maps.

const CELLS := 8
const CELL_TILES := 2
const STRIDE := CELL_TILES + 1
const MAP_SIZE := CELLS * STRIDE + 1
const ROOM_CELLS := 2
const ROOM_TILES := ROOM_CELLS * STRIDE - 1
const EXTRA_ROOMS := 2
const MIN_LOOPS := 3
## 4 m apart, relative to the start room.
const CAT_OFFSETS: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(2, 1), Vector2i(4, 1),
	Vector2i(0, 3), Vector2i(2, 3), Vector2i(4, 3),
]
const GENERATORS := 4
## Minimum walking steps between two generator sites. The path fallback only fits up to 8.
const GENERATOR_SPACING := 8
## Generator sites are at least 1/3 of the farthest walking distance from the start room.
const GENERATOR_DIVISOR := 3
## Gives the sites their own RNG, so they do not move when other draws are added or removed.
const GENERATOR_SALT := 0x67656E
## Fixed: at this spacing, random picks are only proven never to run out for up to 4 sites.
const HEALING_SITES := 4
const HEALING_SPACING := 8
const HEALING_SALT := 0x6865616C


static func generate(map_seed: int) -> MapLayout:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	var layout := MapLayout.new(Vector2i(MAP_SIZE, MAP_SIZE))
	_carve_maze(layout, rng)
	_carve_rooms(layout, rng)
	_add_loops(layout, rng)
	for offset in CAT_OFFSETS:
		layout.cat_spawns.append(layout.rooms[0].position + offset)
	var site_rng := RandomNumberGenerator.new()
	site_rng.seed = map_seed ^ GENERATOR_SALT
	layout.generator_sites = _pick_far_tiles(
			layout, site_rng, GENERATORS, GENERATOR_SPACING, GENERATOR_DIVISOR)
	var healing_rng := RandomNumberGenerator.new()
	healing_rng.seed = map_seed ^ HEALING_SALT
	var open_tiles := layout.walkable_cells().filter(func(tile: Vector2i) -> bool:
		return not layout.rooms[0].has_point(tile) and tile not in layout.generator_sites)
	layout.healing_sites = _pick_spaced(layout, healing_rng, open_tiles, HEALING_SITES, HEALING_SPACING)
	return layout


## Iterative recursive backtracker: connects all the cells as a tree.
static func _carve_maze(layout: MapLayout, rng: RandomNumberGenerator) -> void:
	var start := _random_cell(rng, CELLS)
	var visited := {start: true}
	var path: Array[Vector2i] = [start]
	_carve(layout, _cell_rect(start))
	while not path.is_empty():
		var cell: Vector2i = path.back()
		var unvisited := _neighbours(cell).filter(func(next: Vector2i) -> bool: return not visited.has(next))
		if unvisited.is_empty():
			path.pop_back()
			continue
		var chosen: Vector2i = _pick(unvisited, rng)
		visited[chosen] = true
		path.append(chosen)
		_open(layout, cell, chosen)


## The start room goes in a random corner, the others anywhere that does not overlap.
static func _carve_rooms(layout: MapLayout, rng: RandomNumberGenerator) -> void:
	var far := CELLS - ROOM_CELLS
	_add_room(layout, _random_cell(rng, 2) * far)
	while layout.rooms.size() <= EXTRA_ROOMS:
		_add_room(layout, _random_cell(rng, far + 1))


static func _add_room(layout: MapLayout, cell: Vector2i) -> void:
	var room := Rect2i(_cell_rect(cell).position, Vector2i(ROOM_TILES, ROOM_TILES))
	if layout.rooms.any(func(other: Rect2i) -> bool: return other.intersects(room)):
		return
	layout.rooms.append(room)
	_carve(layout, room)


## Opens a wall in half of the dead ends, then more walls until there are enough loops.
## Each wall opened here adds exactly one loop.
static func _add_loops(layout: MapLayout, rng: RandomNumberGenerator) -> void:
	var dead_ends: Array[Vector2i] = []
	for y in CELLS:
		for x in CELLS:
			if _is_dead_end(layout, Vector2i(x, y)):
				dead_ends.append(Vector2i(x, y))
	var loops := 0
	for i in dead_ends.size() / 2:
		# Partial Fisher-Yates: Array.shuffle() would use the global RNG.
		var other := rng.randi_range(i, dead_ends.size() - 1)
		var cell := dead_ends[other]
		dead_ends[other] = dead_ends[i]
		# Opening an earlier wall may have already fixed this one.
		if _is_dead_end(layout, cell):
			_open(layout, cell, _pick(_closed_neighbours(layout, cell), rng))
			loops += 1
	while loops < MIN_LOOPS:
		var cell := _random_cell(rng, CELLS)
		var closed := _closed_neighbours(layout, cell)
		if not closed.is_empty():
			_open(layout, cell, _pick(closed, rng))
			loops += 1


static func _is_dead_end(layout: MapLayout, cell: Vector2i) -> bool:
	return _neighbours(cell).size() - _closed_neighbours(layout, cell).size() == 1


static func _closed_neighbours(layout: MapLayout, cell: Vector2i) -> Array[Vector2i]:
	return _neighbours(cell).filter(func(next: Vector2i) -> bool:
		# A tile of the wall between the two cells.
		var between := (_cell_rect(cell).position + _cell_rect(next).position + Vector2i.ONE) / 2
		return not layout.is_walkable(between))


static func _neighbours(cell: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for step in MapLayout.NEIGHBOURS:
		if Rect2i(0, 0, CELLS, CELLS).has_point(cell + step):
			found.append(cell + step)
	return found


static func _cell_rect(cell: Vector2i) -> Rect2i:
	return Rect2i(cell * STRIDE + Vector2i.ONE, Vector2i(CELL_TILES, CELL_TILES))


## Carves two neighbouring cells and the wall between them.
static func _open(layout: MapLayout, from: Vector2i, to: Vector2i) -> void:
	_carve(layout, _cell_rect(from).merge(_cell_rect(to)))


static func _carve(layout: MapLayout, rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			layout.tiles[y * layout.size.x + x] = 1


## `count` random tiles at least `spacing` walking steps apart, each at least 1/`divisor` of the
## farthest walking distance from the start room.
static func _pick_far_tiles(layout: MapLayout, rng: RandomNumberGenerator,
		count: int, spacing: int, divisor: int) -> Array[Vector2i]:
	var from_start := layout.distances_from(layout.rooms[0].get_center())
	var steps_to := func(tile: Vector2i) -> int: return from_start[tile.y * layout.size.x + tile.x]
	var cells := layout.walkable_cells()
	var farthest := cells[0]
	for tile in cells:
		if steps_to.call(tile) > steps_to.call(farthest):
			farthest = tile
	var candidates := cells.filter(func(tile: Vector2i) -> bool:
		return steps_to.call(tile) * divisor >= steps_to.call(farthest))
	var picked := _pick_spaced(layout, rng, candidates, count, spacing)
	if picked.size() < count:
		return _tiles_along_path(layout, farthest, steps_to, count, spacing)
	return picked


## Up to `count` random candidates at least `spacing` walking steps apart.
static func _pick_spaced(layout: MapLayout, rng: RandomNumberGenerator,
		candidates: Array[Vector2i], count: int, spacing: int) -> Array[Vector2i]:
	var picked: Array[Vector2i] = []
	while picked.size() < count and not candidates.is_empty():
		var chosen := _pick(candidates, rng)
		picked.append(chosen)
		var from_chosen := layout.distances_from(chosen)
		candidates = candidates.filter(func(tile: Vector2i) -> bool:
			return from_chosen[tile.y * layout.size.x + tile.x] >= spacing)
	return picked


## Fallback: tiles every `spacing` steps back along one shortest path from the farthest tile,
## which must be at least (`count` - 1) * `spacing` steps from the start room.
static func _tiles_along_path(layout: MapLayout, farthest: Vector2i, steps_to: Callable,
		count: int, spacing: int) -> Array[Vector2i]:
	var picked: Array[Vector2i] = []
	var tile := farthest
	while picked.size() < count:
		if (steps_to.call(farthest) - steps_to.call(tile)) % spacing == 0:
			picked.append(tile)
		for offset in MapLayout.NEIGHBOURS:
			var next := tile + offset
			if layout.is_walkable(next) and steps_to.call(next) == steps_to.call(tile) - 1:
				tile = next
				break
	return picked


static func _random_cell(rng: RandomNumberGenerator, side: int) -> Vector2i:
	var x := rng.randi_range(0, side - 1)
	return Vector2i(x, rng.randi_range(0, side - 1))


static func _pick(cells: Array, rng: RandomNumberGenerator) -> Vector2i:
	return cells[rng.randi_range(0, cells.size() - 1)]
