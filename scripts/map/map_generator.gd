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
const ENEMY_SPAWNS := 3
## Minimum walking steps between two enemy spawns.
const ENEMY_SPACING := 6


static func generate(map_seed: int) -> MapLayout:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	var layout := MapLayout.new(Vector2i(MAP_SIZE, MAP_SIZE))
	_carve_maze(layout, rng)
	_carve_rooms(layout, rng)
	_add_loops(layout, rng)
	for offset in CAT_OFFSETS:
		layout.cat_spawns.append(layout.rooms[0].position + offset)
	_pick_enemy_spawns(layout, rng)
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


## Random tiles at least half of the farthest walking distance from the start room.
static func _pick_enemy_spawns(layout: MapLayout, rng: RandomNumberGenerator) -> void:
	var from_start := layout.distances_from(layout.rooms[0].get_center())
	var steps_to := func(tile: Vector2i) -> int: return from_start[tile.y * layout.size.x + tile.x]
	var cells := layout.walkable_cells()
	var farthest := cells[0]
	for tile in cells:
		if steps_to.call(tile) > steps_to.call(farthest):
			farthest = tile
	var candidates := cells.filter(func(tile: Vector2i) -> bool:
		return steps_to.call(tile) * 2 >= steps_to.call(farthest))
	while layout.enemy_spawns.size() < ENEMY_SPAWNS and not candidates.is_empty():
		var chosen := _pick(candidates, rng)
		layout.enemy_spawns.append(chosen)
		var from_chosen := layout.distances_from(chosen)
		candidates = candidates.filter(func(tile: Vector2i) -> bool:
			return from_chosen[tile.y * layout.size.x + tile.x] >= ENEMY_SPACING)
	if layout.enemy_spawns.size() < ENEMY_SPAWNS:
		_spawn_along_path(layout, farthest, steps_to)


## Fallback: tiles every ENEMY_SPACING steps back along one shortest path from the farthest tile.
static func _spawn_along_path(layout: MapLayout, farthest: Vector2i, steps_to: Callable) -> void:
	layout.enemy_spawns.clear()
	var tile := farthest
	while layout.enemy_spawns.size() < ENEMY_SPAWNS:
		if (steps_to.call(farthest) - steps_to.call(tile)) % ENEMY_SPACING == 0:
			layout.enemy_spawns.append(tile)
		for offset in MapLayout.NEIGHBOURS:
			var next := tile + offset
			if layout.is_walkable(next) and steps_to.call(next) == steps_to.call(tile) - 1:
				tile = next
				break


static func _random_cell(rng: RandomNumberGenerator, side: int) -> Vector2i:
	var x := rng.randi_range(0, side - 1)
	return Vector2i(x, rng.randi_range(0, side - 1))


static func _pick(cells: Array, rng: RandomNumberGenerator) -> Vector2i:
	return cells[rng.randi_range(0, cells.size() - 1)]
