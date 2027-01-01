extends Control
## Main menu and lobby (two panels in one scene). Talks to NetworkManager only.

@onready var _menu_panel: Control = %Menu
@onready var _lobby_panel: Control = %Lobby
@onready var _host_button: Button = %HostButton
@onready var _join_button: Button = %JoinButton
@onready var _address_edit: LineEdit = %AddressEdit
@onready var _port_edit: LineEdit = %PortEdit
@onready var _message_label: Label = %MessageLabel
@onready var _player_list: ItemList = %PlayerList
@onready var _start_button: Button = %StartButton
@onready var _waiting_label: Label = %WaitingLabel
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_start_button.pressed.connect(_on_start_pressed)
	_leave_button.pressed.connect(_on_leave_pressed)
	NetworkManager.session_ready.connect(_on_session_ready)
	NetworkManager.player_connected.connect(_on_player_changed)
	NetworkManager.player_disconnected.connect(_on_player_changed)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.session_ended.connect(_on_session_ended)
	_show_menu(NetworkManager.take_message())


func _process(_delta: float) -> void:
	# Admissions in flight have no signal; keep Start in sync with the manager.
	if _lobby_panel.visible:
		_start_button.disabled = not NetworkManager.can_start()


func _on_host_pressed() -> void:
	var port := _read_port()
	if port < 0:
		_message_label.text = "Invalid port (1-65535)."
		return
	var error := NetworkManager.host(port)
	if error != OK:
		_message_label.text = "Could not host on port %d (%s)." % [port, error_string(error)]


func _on_join_pressed() -> void:
	var port := _read_port()
	if port < 0:
		_message_label.text = "Invalid port (1-65535)."
		return
	var error := NetworkManager.join(_address_edit.text.strip_edges(), port)
	if error == ERR_INVALID_PARAMETER:
		_message_label.text = "Invalid address or port."
	elif error != OK:
		_message_label.text = "Could not connect (%s)." % error_string(error)
	else:
		_message_label.text = "Connecting..."
		_set_inputs_enabled(false)


func _on_start_pressed() -> void:
	NetworkManager.start_game()


func _on_leave_pressed() -> void:
	NetworkManager.leave()


func _on_session_ready() -> void:
	_menu_panel.visible = false
	_lobby_panel.visible = true
	_refresh_lobby()


func _on_player_changed(_peer_id: int) -> void:
	_refresh_lobby()


func _on_connection_failed(message: String) -> void:
	_show_menu(message)


func _on_session_ended(_message: String) -> void:
	_show_menu(NetworkManager.take_message())


## Rebuilt from the registry on every event, never incrementally.
func _refresh_lobby() -> void:
	_player_list.clear()
	var own_id := multiplayer.get_unique_id()
	var number := 1
	for id in NetworkManager.get_player_ids():
		var label := "Player %d" % number
		if id == 1:
			label += " (host)"
		if id == own_id:
			label += " (you)"
		_player_list.add_item(label)
		number += 1
	var is_host := multiplayer.is_server()
	_start_button.visible = is_host
	_start_button.disabled = not NetworkManager.can_start()
	_waiting_label.visible = not is_host


func _show_menu(message: String) -> void:
	_menu_panel.visible = true
	_lobby_panel.visible = false
	_message_label.text = message
	_set_inputs_enabled(true)


func _set_inputs_enabled(enabled: bool) -> void:
	_host_button.disabled = not enabled
	_join_button.disabled = not enabled
	_address_edit.editable = enabled
	_port_edit.editable = enabled


## Returns the port, or -1 when the text is not an integer in 1-65535.
func _read_port() -> int:
	var text := _port_edit.text.strip_edges()
	if not text.is_valid_int():
		return -1
	var port := text.to_int()
	return port if port >= 1 and port <= 65535 else -1
