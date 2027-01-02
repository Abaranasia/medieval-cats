extends GutTest
## Routes around walls on small hand-made layouts.

## A cup of walls around (4, 2), open to the north.
const U_MAP: Array[String] = [
	"#########",
	"#.......#",
	"#.#...#.#",
	"#.#...#.#",
	"#.#####.#",
	"#.......#",
	"#########",
]


func _layout(rows: Array[String]) -> MapLayout:
	var layout := MapLayout.new(Vector2i(rows[0].length(), rows.size()))
	for y in rows.size():
		for x in rows[y].length():
			layout.tiles[y * layout.size.x + x] = int(rows[y][x] == ".")
	return layout


## Tiles visited by taking one waypoint after another, starting with `from`.
func _route(layout: MapLayout, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var navigator := MapNavigator.new(layout)
	var goal := layout.cell_to_world(to)
	var point := layout.cell_to_world(from)
	var tiles: Array[Vector2i] = [from]
	for step in 40:
		point = navigator.next_waypoint(point, goal)
		tiles.append(layout.world_to_cell(point))
		if point == goal:
			break
	return tiles


func _assert_walkable_steps(layout: MapLayout, route: Array[Vector2i]) -> void:
	for index in range(1, route.size()):
		var tile := route[index]
		var previous := route[index - 1]
		var step := (tile - previous).abs()
		assert_true(layout.is_walkable(tile), "%s is floor" % tile)
		assert_eq(maxi(step.x, step.y), 1, "%s to %s is one step" % [previous, tile])
		assert_true(layout.is_walkable(Vector2i(tile.x, previous.y))
				and layout.is_walkable(Vector2i(previous.x, tile.y)), "%s to %s cuts no corner" % [previous, tile])


func test_leads_out_of_a_u_shaped_wall_to_the_goal() -> void:
	var layout := _layout(U_MAP)

	var route := _route(layout, Vector2i(4, 2), Vector2i(4, 5))

	assert_eq(route.back(), Vector2i(4, 5))
	assert_true(route.any(func(tile: Vector2i) -> bool: return tile.y == 1), "leaves the cup")
	_assert_walkable_steps(layout, route)


func test_follows_the_goal_when_it_moves() -> void:
	var layout := _layout(U_MAP)
	var navigator := MapNavigator.new(layout)
	var from := layout.cell_to_world(Vector2i(4, 1))

	var west := navigator.next_waypoint(from, layout.cell_to_world(Vector2i(1, 5)))
	var east := navigator.next_waypoint(from, layout.cell_to_world(Vector2i(7, 5)))

	assert_eq(layout.world_to_cell(west), Vector2i(3, 1))
	assert_eq(layout.world_to_cell(east), Vector2i(5, 1))
	var route := _route(layout, Vector2i(4, 1), Vector2i(7, 3))
	assert_eq(route.back(), Vector2i(7, 3))
	_assert_walkable_steps(layout, route)


func test_goes_around_a_corner_instead_of_cutting_it() -> void:
	var layout := _layout(["####", "#.##", "#..#", "####"])
	var navigator := MapNavigator.new(layout)

	var waypoint := navigator.next_waypoint(
			layout.cell_to_world(Vector2i(1, 1)), layout.cell_to_world(Vector2i(2, 2)))

	assert_eq(waypoint, layout.cell_to_world(Vector2i(1, 2)))


func test_heads_straight_for_a_goal_one_step_away() -> void:
	var layout := _layout(U_MAP)
	var navigator := MapNavigator.new(layout)
	var goal := layout.cell_to_world(Vector2i(4, 3)) + Vector3(0.6, 0.0, 0.3)

	var waypoint := navigator.next_waypoint(layout.cell_to_world(Vector2i(3, 2)), goal)

	assert_eq(waypoint, goal)


func test_points_outside_the_map_are_safe() -> void:
	var layout := _layout(U_MAP)
	var navigator := MapNavigator.new(layout)
	var inside := layout.cell_to_world(Vector2i(1, 1))
	var far := Vector3(500.0, 0.0, 500.0)

	var back := navigator.next_waypoint(-far, layout.cell_to_world(Vector2i(4, 5)))
	var towards := navigator.next_waypoint(inside, far)

	assert_true(back.is_finite())
	assert_true(layout.is_walkable(layout.world_to_cell(towards)), "a partial route stays on the floor")


func test_without_any_route_returns_the_goal() -> void:
	var layout := _layout(["#####", "#.#.#", "#####"])
	var navigator := MapNavigator.new(layout)
	var goal := layout.cell_to_world(Vector2i(3, 1))

	assert_eq(navigator.next_waypoint(layout.cell_to_world(Vector2i(1, 1)), goal), goal)
