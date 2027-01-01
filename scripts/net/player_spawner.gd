class_name PlayerSpawner
extends MultiplayerSpawner
## Spawns one cat per ready peer once the ready barrier opens and frees it on disconnect.

const CAT_SCENE := preload("res://scenes/player/cat.tscn")

## Parent of the spawn markers; one is chosen by sorted peer-id index.
@export var spawn_points: Node3D
@export var camera_rig: CameraRig


func _ready() -> void:
	# Must be set on every peer before reporting ready, or spawn packets fail.
	spawn_function = _spawn_cat
	# A level with broken wiring still runs, so say what is missing.
	if spawn_points == null or spawn_points.get_child_count() == 0:
		push_error("PlayerSpawner: spawn_points is unset or empty; cats will spawn at the origin.")
	if camera_rig == null:
		push_error("PlayerSpawner: camera_rig is unset; the camera will not follow the local cat.")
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
	cat.color_index = info["color_index"]
	cat.set_multiplayer_authority(peer_id, true)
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
	var players := get_node_or_null(spawn_path)
	if players == null:
		return
	var cat := players.get_node_or_null(str(peer_id))
	if cat != null:
		cat.queue_free()


func _on_player_entered(node: Node) -> void:
	var cat := node as Cat
	if cat == null or camera_rig == null:
		return
	if cat.get_multiplayer_authority() == multiplayer.get_unique_id():
		camera_rig.follow(cat)
