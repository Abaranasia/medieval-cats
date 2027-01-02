class_name MapNavigator
extends RefCounted
## Walkable routes over a MapLayout.

var _layout: MapLayout
var _grid := AStarGrid2D.new()


func _init(layout: MapLayout) -> void:
	_layout = layout
	_grid.region = Rect2i(Vector2i.ZERO, layout.size)
	# Diagonals only across an open square, so a body never clips a wall corner.
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y in layout.size.y:
		for x in layout.size.x:
			_grid.set_point_solid(Vector2i(x, y), not layout.is_walkable(Vector2i(x, y)))


## Where to head next to walk from `from` to `to`: the center of the next tile, or `to`
## itself when it is at most one step away or no route leads towards it.
func next_waypoint(from: Vector3, to: Vector3) -> Vector3:
	var path := _grid.get_id_path(_tile(from), _tile(to), true)
	return to if path.size() <= 2 else _layout.cell_to_world(path[1])


## The tile of a point, pulled back onto the grid when outside it.
func _tile(point: Vector3) -> Vector2i:
	return _layout.world_to_cell(point).clamp(Vector2i.ZERO, _layout.size - Vector2i.ONE)
