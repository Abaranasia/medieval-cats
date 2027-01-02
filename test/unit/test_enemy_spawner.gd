extends GutTest
## Enemy slots, replacement delay and stats; the offline peer acts as server.

const ARENA_SCENE := preload("res://scenes/levels/test_arena.tscn")

var _enemies: Node3D
var _spawner: EnemySpawner


func before_each() -> void:
	var level: Node3D = add_child_autofree(Node3D.new())
	_enemies = Node3D.new()
	_enemies.name = "Enemies"
	level.add_child(_enemies)
	var points := Node3D.new()
	for x: float in [2.0, 4.0, 6.0]:
		var marker := Marker3D.new()
		marker.position = Vector3(x, 0, 0)
		points.add_child(marker)
	level.add_child(points)
	_spawner = EnemySpawner.new()
	_spawner.spawn_points = points
	_spawner.spawn_path = NodePath("../Enemies")
	_spawner.respawn_delay = 0.2
	_spawner.enemy_health = 9
	level.add_child(_spawner)


func _living() -> Array:
	return _enemies.get_children().filter(func(e: Node) -> bool: return not e.is_queued_for_deletion())


func test_fills_three_slots_only_once_all_players_are_ready() -> void:
	assert_eq(_enemies.get_child_count(), 0)

	NetworkManager.all_players_ready.emit()

	var enemies := _living()
	assert_eq(enemies.size(), 3)
	assert_eq(enemies.map(func(e: Enemy) -> int: return e.enemy_id), [0, 1, 2])
	assert_eq(enemies.map(func(e: Enemy) -> int: return e.health.maximum), [9, 9, 9])
	assert_eq(enemies.map(func(e: Enemy) -> float: return e.position.x), [2.0, 4.0, 6.0])


func test_dead_enemy_is_removed_then_replaced_after_the_delay() -> void:
	NetworkManager.all_players_ready.emit()
	var first: Enemy = _living()[0]

	first.health.take_damage(9)
	await wait_physics_frames(2)
	assert_eq(_living().size(), 2)

	await wait_seconds(0.4)
	var enemies := _living()
	assert_eq(enemies.size(), 3)
	assert_eq(enemies[2].enemy_id, 3)
	assert_eq(enemies[2].health.current, 9)
	assert_eq(enemies[2].position.x, 2.0)


func test_first_and_replacement_enemies_get_the_navigator() -> void:
	var navigator := MapNavigator.new(MapGenerator.generate(1))
	_spawner.navigator = navigator
	NetworkManager.all_players_ready.emit()

	assert_eq(_living().map(func(e: Enemy) -> MapNavigator: return e.navigator), [navigator, navigator, navigator])
	(_living()[0] as Enemy).health.take_damage(9)
	await wait_seconds(0.4)

	var replacement: Enemy = _living()[2]
	assert_eq(replacement.enemy_id, 3)
	assert_same(replacement.navigator, navigator)


func test_never_exceeds_the_slot_count() -> void:
	NetworkManager.all_players_ready.emit()
	for enemy: Enemy in _living():
		enemy.health.take_damage(9)
		enemy.health.take_damage(9)

	await wait_seconds(0.6)

	assert_eq(_living().size(), 3)


func test_arena_wires_the_enemy_spawner() -> void:
	var arena: Node = autofree(ARENA_SCENE.instantiate())
	var spawner: EnemySpawner = arena.get_node("EnemySpawner")

	assert_eq(spawner.spawn_points, arena.get_node("EnemySpawnPoints"))
	assert_eq(spawner.get_node(spawner.spawn_path), arena.get_node("Enemies"))
	assert_eq(spawner.spawn_points.get_child_count(), spawner.slot_count)
