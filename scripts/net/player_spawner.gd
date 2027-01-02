class_name PlayerSpawner
extends MultiplayerSpawner
## Spawns one cat per ready peer once the ready barrier opens and frees it on disconnect.
## The server also respawns dead cats: the spawner outlives them.

const CAT_SCENE := preload("res://scenes/player/cat.tscn")

## Parent of the spawn markers; one is chosen by sorted peer-id index.
@export var spawn_points: Node3D
@export var camera_rig: CameraRig
## Bound to the local cat only.
@export var countdown: RespawnCountdown
@export var respawn_delay: float = 5.0


func _ready() -> void:
	# Must be set on every peer before reporting ready, or spawn packets fail.
	spawn_function = _spawn_cat
	# A level with broken wiring still runs, so say what is missing.
	if spawn_points == null or spawn_points.get_child_count() == 0:
		push_error("PlayerSpawner: spawn_points is unset or empty; cats will spawn at the origin.")
	if camera_rig == null:
		push_error("PlayerSpawner: camera_rig is unset; the camera will not follow the local cat.")
	if countdown == null:
		push_error("PlayerSpawner: countdown is unset; a dead player will see no respawn countdown.")
	var players := get_node_or_null(spawn_path)
	if players == null:
		push_error("PlayerSpawner: spawn_path does not point to a node.")
	else:
		players.child_entered_tree.connect(_on_player_entered)
	NetworkManager.all_players_ready.connect(_on_all_players_ready)
	NetworkManager.player_disconnected.connect(_on_player_disconnected)
	NetworkManager.report_level_ready()


func _spawn_cat(data: Variant) -> Node:
	var info: Dictionary = data
	var peer_id: int = info["peer_id"]
	var cat := CAT_SCENE.instantiate() as Cat
	cat.name = str(peer_id)
	cat.position = info["position"]
	cat.spawn_position = info["position"]
	cat.color_index = info["color_index"]
	cat.set_multiplayer_authority(peer_id, true)
	# The recursive call above also took Health; only the server may change it.
	var health: Health = cat.get_node("Health")
	health.set_multiplayer_authority(1)
	health.setup(cat.max_health)
	return cat


func _on_all_players_ready() -> void:
	if not multiplayer.is_server():
		return
	var ids := NetworkManager.get_player_ids()
	for index in ids.size():
		spawn({
			"peer_id": ids[index],
			"position": _spawn_position(index),
			"color_index": index,
		})


func _spawn_position(index: int) -> Vector3:
	if spawn_points == null or spawn_points.get_child_count() == 0:
		return Vector3.ZERO
	var marker := spawn_points.get_child(index % spawn_points.get_child_count()) as Node3D
	return marker.position


func _on_player_disconnected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var cat := _find_cat(peer_id)
	if cat != null:
		cat.queue_free()


## Null when that peer has no cat (it left, or never spawned).
func _find_cat(peer_id: int) -> Cat:
	var players := get_node_or_null(spawn_path)
	if players == null:
		return null
	return players.get_node_or_null(str(peer_id)) as Cat


func _on_player_entered(node: Node) -> void:
	var cat := node as Cat
	if cat == null:
		return
	if multiplayer.is_server():
		# The cat is not ready yet, so its onready health reference is unset.
		(cat.get_node("Health") as Health).died.connect(_on_cat_died.bind(cat))
	if cat.get_multiplayer_authority() != multiplayer.get_unique_id():
		return
	if camera_rig != null:
		camera_rig.follow(cat)
	if countdown != null:
		countdown.track(cat.get_node("Health") as Health, respawn_delay)


## Server only.
func _on_cat_died(cat: Cat) -> void:
	# Bound by value: the cat may be gone when the timer fires.
	get_tree().create_timer(respawn_delay).timeout.connect(
			_respawn.bind(cat.get_multiplayer_authority(), cat.spawn_position))


func _respawn(peer_id: int, position: Vector3) -> void:
	var cat := _find_cat(peer_id)
	if cat != null:
		_respawn_cat.rpc(peer_id, position, cat.life + 1)


## The server numbers the lives, so peers cannot drift apart.
@rpc("authority", "call_local", "reliable")
func _respawn_cat(peer_id: int, position: Vector3, life: int) -> void:
	var cat := _find_cat(peer_id)
	if cat != null:
		cat.respawn_at(position, life)
