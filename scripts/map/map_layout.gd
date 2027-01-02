class_name MapLayout
extends RefCounted
## Tile grid of a map, centered on the world origin. Read-only after generation.

const TILE_SIZE := 2.0
const NEIGHBOURS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var size: Vector2i
## Row-major, 1 = floor.
var tiles: PackedByteArray
## Tile rects; the first one is the start room.
var rooms: Array[Rect2i] = []
## Tiles in the start room.
var cat_spawns: Array[Vector2i] = []
## Tiles where the enemy generators stand.
var generator_sites: Array[Vector2i] = []
## Tiles where the healing pickups lie.
var healing_sites: Array[Vector2i] = []


## Starts as solid wall.
func _init(grid_size: Vector2i) -> void:
	size = grid_size
	tiles.resize(size.x * size.y)


func is_walkable(tile: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(tile) and tiles[tile.y * size.x + tile.x] == 1


## Row-major, so the order is the same on every peer.
func walkable_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			if is_walkable(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	return cells


## Center of the tile, on the ground.
func cell_to_world(tile: Vector2i) -> Vector3:
	var flat := (Vector2(tile) + Vector2(0.5, 0.5) - Vector2(size) / 2.0) * TILE_SIZE
	return Vector3(flat.x, 0.0, flat.y)


func world_to_cell(point: Vector3) -> Vector2i:
	return Vector2i((Vector2(point.x, point.z) / TILE_SIZE + Vector2(size) / 2.0).floor())


## Row-major 4-way walking steps from `tile`; -1 where it cannot be reached.
func distances_from(tile: Vector2i) -> PackedInt32Array:
	var steps := PackedInt32Array()
	steps.resize(tiles.size())
	steps.fill(-1)
	if not is_walkable(tile):
		return steps
	steps[tile.y * size.x + tile.x] = 0
	var pending: Array[Vector2i] = [tile]
	var head := 0
	while head < pending.size():
		var current := pending[head]
		head += 1
		for offset in NEIGHBOURS:
			var next := current + offset
			if is_walkable(next) and steps[next.y * size.x + next.x] == -1:
				steps[next.y * size.x + next.x] = steps[current.y * size.x + current.x] + 1
				pending.append(next)
	return steps
