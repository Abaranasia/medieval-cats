extends Node
## Session core (autoload): transport, admission, registry and scene transitions.
## UI and levels talk to this node only through its API and signals.

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 6 ## Includes the host.
const CONNECT_TIMEOUT := 8.0 ## Covers admission too.
## Extra ENet slots so surplus peers can be told why they are rejected.
const EXTRA_SLOTS := 4
## After the game starts, peers that have not reported their level ready by then are kicked.
const READY_TIMEOUT_SECONDS := 20.0

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const LEVEL_SCENE := "res://scenes/levels/labyrinth.tscn"

enum State { OFFLINE, CONNECTING, LOBBY, IN_GAME }

## Admission codes sent from server to client during the auth handshake.
enum Admission { OK, FULL, STARTED }

signal session_ready ## Hosting, or admitted as a client.
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_failed(message: String)
signal session_ended(message: String)
signal all_players_ready ## Server only (also emitted offline for a standalone level).

var state: State = State.OFFLINE
## Seed of the current game's map, chosen by the host; 0 outside a game.
var map_seed: int = 0

var _registry: Dictionary = {} ## peer_id -> true, admitted peers.
var _pending: Dictionary = {} ## peer_id -> true, authenticated but not yet connected (server only).
var _ready_peers: Dictionary = {} ## peer_id -> true, peers that finished loading the level (server only).
var _barrier_fired: bool = false
var _ready_generation: int = 0 ## Bumped on game start, barrier completion and reset; invalidates stale ready timers.
var _rejection_message: String = ""
var _message: String = ""
var _timeout_timer: Timer


func _ready() -> void:
	var mp := multiplayer as SceneMultiplayer
	mp.auth_callback = _auth_callback
	mp.auth_timeout = CONNECT_TIMEOUT
	mp.peer_authenticating.connect(_on_peer_authenticating)
	mp.peer_authentication_failed.connect(_on_peer_authentication_failed)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	_timeout_timer = Timer.new()
	_timeout_timer.one_shot = true
	_timeout_timer.wait_time = CONNECT_TIMEOUT
	_timeout_timer.timeout.connect(_on_connect_timeout)
	add_child(_timeout_timer)


func _notification(what: int) -> void:
	# Close the peer on window close so the other side notices promptly.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_reset_session()


# --- Public API -------------------------------------------------------------


func host(port: int = DEFAULT_PORT) -> Error:
	if state != State.OFFLINE:
		return ERR_ALREADY_IN_USE
	if port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_server(port, MAX_PLAYERS - 1 + EXTRA_SLOTS)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_registry[1] = true
	state = State.LOBBY
	session_ready.emit()
	return OK


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	if state != State.OFFLINE:
		return ERR_ALREADY_IN_USE
	if port < 1 or port > 65535 or not _is_valid_address(address):
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_client(address, port)
	if error != OK:
		return error
	_rejection_message = ""
	multiplayer.multiplayer_peer = peer
	state = State.CONNECTING
	_timeout_timer.start()
	return OK


## Leaves the session (any state) and returns to the menu with an optional message.
func leave(message: String = "") -> void:
	_reset_session()
	_return_to_menu(message)


func can_start() -> bool:
	return state == State.LOBBY and multiplayer.is_server() and _pending.is_empty()


## Host only. Ignored on clients and when admissions are still pending.
func start_game() -> void:
	if not multiplayer.is_server() or not can_start():
		return
	_load_game.rpc(randi())


## Called by the level's spawner once it can receive spawn packets.
func report_level_ready() -> void:
	# Deferred so spawning never happens while the level is still setting up its children.
	_report_ready.call_deferred()


func _report_ready() -> void:
	if state == State.OFFLINE:
		# Standalone level run: no barrier to wait for.
		all_players_ready.emit()
	elif multiplayer.is_server():
		_mark_ready(1)
	else:
		_level_ready.rpc_id(1)


## Sorted peer ids; [1] when offline.
func get_player_ids() -> Array[int]:
	var ids: Array[int] = []
	if _registry.is_empty():
		ids.append(1)
		return ids
	for id: int in _registry.keys():
		ids.append(id)
	ids.sort()
	return ids


## Returns the pending menu message once, then clears it.
func take_message() -> String:
	var message := _message
	_message = ""
	return message


# --- Validation ---------------------------------------------------------------


## Digits-and-dots input must be a valid IPv4 address; otherwise a hostname pattern.
func _is_valid_address(address: String) -> bool:
	if address.is_empty():
		return false
	var digits_and_dots := RegEx.create_from_string("^[0-9.]+$")
	if digits_and_dots.search(address) != null:
		return address.is_valid_ip_address()
	var hostname := RegEx.create_from_string("^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*$")
	return address.length() <= 253 and hostname.search(address) != null


# --- Admission (spike 1.2: UNVERIFIED, needs 2 instances) -----------------------
# Fallback if the rejection code does not reach the client on 4.8: admit the peer
# (complete_auth), send a reject RPC, then disconnect_peer after a short delay.


func _on_peer_authenticating(id: int) -> void:
	var mp := multiplayer as SceneMultiplayer
	if multiplayer.is_server():
		var code: Admission = _admission_code()
		mp.send_auth(id, PackedByteArray([code]))
		if code == Admission.OK:
			_pending[id] = true
			mp.complete_auth(id)
	# Clients wait for the server's code in _auth_callback.


func _on_peer_authentication_failed(id: int) -> void:
	_pending.erase(id)


func _admission_code() -> Admission:
	if state == State.IN_GAME:
		return Admission.STARTED
	if _registry.size() + _pending.size() >= MAX_PLAYERS:
		return Admission.FULL
	return Admission.OK


## Runs on both sides for every auth packet. Only the client acts on it.
func _auth_callback(id: int, data: PackedByteArray) -> void:
	if multiplayer.is_server() or data.is_empty():
		return
	var code: int = data[0]
	var mp := multiplayer as SceneMultiplayer
	if code == Admission.OK:
		mp.complete_auth(id)
		return
	_rejection_message = "Session is full." if code == Admission.FULL else "Game already started."
	print("[net] rejected by server: ", _rejection_message) # Spike 1.2 evidence.
	# Close outside the callback so the reason is not lost mid-handshake.
	_fail_connection.call_deferred(_rejection_message)


# --- Peer events ----------------------------------------------------------------


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_pending.erase(id)
		_registry[id] = true
		player_connected.emit(id)
		return
	if id == 1:
		# The server is the first peer a client sees: that is admission.
		if state != State.CONNECTING:
			return
		_timeout_timer.stop()
		_registry[multiplayer.get_unique_id()] = true
		_registry[1] = true
		state = State.LOBBY
		session_ready.emit()
		return
	_registry[id] = true
	player_connected.emit(id)


func _on_peer_disconnected(id: int) -> void:
	_pending.erase(id)
	_ready_peers.erase(id)
	_registry.erase(id)
	player_disconnected.emit(id)
	if multiplayer.is_server() and state == State.IN_GAME:
		_check_barrier() # The remaining peers may all be ready now.


func _on_connection_failed() -> void:
	_fail_connection.call_deferred("Could not connect to the server.")


func _on_server_disconnected() -> void:
	_end_session.call_deferred("Host disconnected.")


func _on_connect_timeout() -> void:
	if state == State.CONNECTING:
		_fail_connection("Connection timed out.")


# --- Game start and ready barrier ------------------------------------------------


@rpc("authority", "call_local", "reliable")
func _load_game(new_seed: int) -> void:
	map_seed = new_seed # Before the level change, which builds from it.
	state = State.IN_GAME
	_ready_peers.clear()
	_barrier_fired = false
	_ready_generation += 1
	if multiplayer.is_server():
		get_tree().create_timer(READY_TIMEOUT_SECONDS).timeout.connect(_on_ready_timeout.bind(_ready_generation))
	_change_to_level()


## Separate so tests can load a game without changing their own scene.
func _change_to_level() -> void:
	get_tree().change_scene_to_file.call_deferred(LEVEL_SCENE)


## Server only. Kicks peers that never reported ready; the disconnect re-runs the barrier.
func _on_ready_timeout(generation: int) -> void:
	if generation != _ready_generation or state != State.IN_GAME or _barrier_fired:
		return
	var timed_out: Array[int] = []
	for id: int in _registry.keys():
		if id != 1 and not _ready_peers.has(id):
			timed_out.append(id)
	if timed_out.is_empty():
		return
	print("[net] ready timeout, kicking peers: ", timed_out)
	for id: int in timed_out:
		multiplayer.multiplayer_peer.disconnect_peer(id)


@rpc("any_peer", "reliable")
func _level_ready() -> void:
	if multiplayer.is_server():
		_mark_ready(multiplayer.get_remote_sender_id())


func _mark_ready(peer_id: int) -> void:
	if state != State.IN_GAME or not _registry.has(peer_id):
		return
	_ready_peers[peer_id] = true
	_check_barrier()


func _check_barrier() -> void:
	if _barrier_fired:
		return
	for id: int in _registry.keys():
		if not _ready_peers.has(id):
			return
	_barrier_fired = true
	_ready_generation += 1 # Cancels the pending ready timer.
	all_players_ready.emit()


# --- Teardown -----------------------------------------------------------------------


func _fail_connection(message: String) -> void:
	if state != State.CONNECTING:
		return
	_reset_session()
	connection_failed.emit(message)


func _end_session(message: String) -> void:
	if state == State.OFFLINE:
		return
	_reset_session()
	_return_to_menu(message)


func _return_to_menu(message: String) -> void:
	_message = message
	session_ended.emit(message)
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path != MENU_SCENE:
		get_tree().change_scene_to_file.call_deferred(MENU_SCENE)


## Idempotent: stop timer, close peer, clear all session sets, state OFFLINE.
func _reset_session() -> void:
	if _timeout_timer != null:
		_timeout_timer.stop()
	var peer := multiplayer.multiplayer_peer
	if peer != null and not peer is OfflineMultiplayerPeer:
		peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_registry.clear()
	_pending.clear()
	_ready_peers.clear()
	_barrier_fired = false
	_ready_generation += 1
	map_seed = 0
	state = State.OFFLINE
