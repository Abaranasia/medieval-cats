class_name EnemySpawner
extends MultiplayerSpawner
## Keeps a fixed number of enemy slots filled. Only the server spawns and frees.
## A slot whose spawn point is a destroyed generator stays empty.

const ENEMY_SCENE := preload("res://scenes/enemy/enemy.tscn")

## Parent of the spawn points (markers or generators), one per slot.
@export var spawn_points: Node3D
@export var slot_count: int = 3
@export var respawn_delay: float = 10.0
@export var enemy_health: int = 75

## Set by the level on the server; handed to every enemy.
var navigator: MapNavigator

## A replacement gets a new id, so a late hit on the dead enemy misses it.
var _next_id: int = 0


func _ready() -> void:
	spawn_function = _spawn_enemy
	if spawn_points == null or spawn_points.get_child_count() == 0:
		push_error("EnemySpawner: spawn_points is unset or empty; enemies will spawn at the origin.")
	NetworkManager.all_players_ready.connect(_on_all_players_ready)


## Server only: frees every enemy without counting it as a death.
func clear_enemies() -> void:
	if not multiplayer.is_server():
		return
	for enemy in get_node(spawn_path).get_children():
		enemy.queue_free()


func _spawn_enemy(data: Variant) -> Node:
	var info: Dictionary = data
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	enemy.enemy_id = info["enemy_id"]
	enemy.navigator = navigator
	enemy.name = "Enemy%d" % enemy.enemy_id
	enemy.position = info["position"]
	(enemy.get_node("Health") as Health).setup(info["max_health"])
	return enemy


## Stats are chosen per spawn; party-size scaling would go here.
func _stats_for_spawn() -> Dictionary:
	return {"max_health": enemy_health}


func _on_all_players_ready() -> void:
	if not multiplayer.is_server():
		return
	for slot in slot_count:
		_fill_slot(slot)


func _fill_slot(slot: int) -> void:
	# Checked when the replacement is due, which also cancels one already pending.
	var generator := _spawn_point(slot) as EnemyGenerator
	if generator != null and not generator.health.is_alive():
		return
	var data := _stats_for_spawn()
	data["enemy_id"] = _next_id
	data["position"] = _spawn_position(slot)
	_next_id += 1
	var enemy := spawn(data) as Enemy
	enemy.health.died.connect(_on_enemy_died.bind(enemy, slot))


## Null without spawn points.
func _spawn_point(slot: int) -> Node3D:
	if spawn_points == null or spawn_points.get_child_count() == 0:
		return null
	return spawn_points.get_child(slot % spawn_points.get_child_count()) as Node3D


func _spawn_position(slot: int) -> Vector3:
	var point := _spawn_point(slot)
	return Vector3.ZERO if point == null else point.position


func _on_enemy_died(enemy: Enemy, slot: int) -> void:
	enemy.queue_free() # The MultiplayerSpawner removes it on every peer.
	get_tree().create_timer(respawn_delay).timeout.connect(_fill_slot.bind(slot))
