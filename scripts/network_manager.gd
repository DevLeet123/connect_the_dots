extends Node

signal connected_to_server
signal disconnected_from_server(reason: String)
signal room_updated(state: Dictionary)
signal match_started(state: Dictionary)
signal move_received(slot: int, is_h: bool, row: int, col: int)
signal rematch_received(state: Dictionary)
signal room_error(message: String)
signal status_changed(message: String)

const SETTINGS_PATH := "user://network_settings.cfg"
const DEFAULT_SERVER_URL := "wss://connect-the-dots-zqni.onrender.com"
const DEFAULT_PLAYER_NAME := "Player"

var server_url: String = DEFAULT_SERVER_URL
var player_name: String = DEFAULT_PLAYER_NAME

var _socket: WebSocketPeer = null
var _was_open: bool = false
var _pending_payload: Dictionary = {}

var is_connected_to_server: bool = false
var is_connecting: bool = false
var in_room: bool = false
var room_code: String = ""
var my_slot: int = -1
var is_host: bool = false
var room_state: Dictionary = {}


func _ready() -> void:
	_load_settings()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		server_url = str(cfg.get_value("network", "server_url", DEFAULT_SERVER_URL)).strip_edges()
		player_name = str(cfg.get_value("network", "player_name", DEFAULT_PLAYER_NAME)).strip_edges()
	if server_url.is_empty():
		server_url = DEFAULT_SERVER_URL
	if player_name.is_empty():
		player_name = DEFAULT_PLAYER_NAME


func save_settings(url: String, p_name: String) -> void:
	server_url = url.strip_edges()
	if server_url.is_empty():
		server_url = DEFAULT_SERVER_URL
	player_name = p_name.strip_edges()
	if player_name.is_empty():
		player_name = DEFAULT_PLAYER_NAME
	var cfg := ConfigFile.new()
	cfg.set_value("network", "server_url", server_url)
	cfg.set_value("network", "player_name", player_name)
	cfg.save(SETTINGS_PATH)


func create_room(
	url: String,
	p_name: String,
	player_count: int,
	is_ai_list: Array[bool],
	board_rows: int,
	board_cols: int
) -> void:
	save_settings(url, p_name)
	var ai_flags: Array = []
	for i in range(player_count):
		ai_flags.append(false if i == 0 else bool(is_ai_list[i]))
	_pending_payload = {
		"type": "create_room",
		"player_name": player_name,
		"player_count": player_count,
		"is_ai_list": ai_flags,
		"board_rows": board_rows,
		"board_cols": board_cols,
	}
	_connect_socket(server_url)


func join_room(url: String, p_name: String, code: String) -> void:
	save_settings(url, p_name)
	var clean_code: String = code.strip_edges().to_upper()
	if clean_code.length() < 4:
		room_error.emit("Enter a valid room code.")
		return
	_pending_payload = {
		"type": "join_room",
		"player_name": player_name,
		"code": clean_code,
	}
	_connect_socket(server_url)


func start_online_match() -> void:
	if not in_room or not is_host:
		return
	_send_json({"type": "start_match"})


func send_move(slot: int, is_h: bool, row: int, col: int) -> void:
	if not in_room or not is_connected_to_server:
		return
	_send_json({
		"type": "move",
		"slot": slot,
		"h": is_h,
		"r": row,
		"c": col,
	})


func request_rematch() -> void:
	if not in_room or not is_host:
		return
	_send_json({"type": "rematch"})


func leave_room() -> void:
	if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send_json({"type": "leave_room"})
		_socket.close(1000, "Left room")
	_reset_connection_state()


func _connect_socket(url: String) -> void:
	_reset_connection_state()
	_socket = WebSocketPeer.new()
	var err: Error = _socket.connect_to_url(url)
	if err != OK:
		_socket = null
		room_error.emit("Could not connect to %s (error %d)." % [url, err])
		return
	is_connecting = true
	status_changed.emit("Connecting to %s..." % url)


func _reset_connection_state() -> void:
	if _socket != null:
		var st: int = _socket.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN or st == WebSocketPeer.STATE_CONNECTING:
			_socket.close(1000, "Client reset")
	_socket = null
	_was_open = false
	is_connected_to_server = false
	is_connecting = false
	in_room = false
	room_code = ""
	my_slot = -1
	is_host = false
	room_state = {}


func _send_json(payload: Dictionary) -> void:
	if _socket == null or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_socket.send_text(JSON.stringify(payload))


func _process(_delta: float) -> void:
	if _socket == null:
		return

	_socket.poll()
	var state: int = _socket.get_ready_state()

	if state == WebSocketPeer.STATE_OPEN:
		if not _was_open:
			_was_open = true
			is_connecting = false
			is_connected_to_server = true
			connected_to_server.emit()
			if not _pending_payload.is_empty():
				var to_send: Dictionary = _pending_payload.duplicate(true)
				_pending_payload.clear()
				_send_json(to_send)

		while _socket.get_available_packet_count() > 0:
			var raw: String = _socket.get_packet().get_string_from_utf8()
			_handle_message(raw)

	elif state == WebSocketPeer.STATE_CLOSED:
		var close_reason: String = _socket.get_close_reason()
		var was_connected_before: bool = _was_open
		_reset_connection_state()
		if not was_connected_before:
			room_error.emit("Connection failed. Make sure the room server is running at %s." % server_url)
		else:
			var msg: String = close_reason if not close_reason.is_empty() else "Disconnected from room server."
			disconnected_from_server.emit(msg)


func _handle_message(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed as Dictionary
	var msg_type: String = str(data.get("type", ""))

	match msg_type:
		"room_state":
			_apply_room_state(data)
			room_updated.emit(room_state)
		"match_started":
			_apply_room_state(data)
			match_started.emit(room_state)
		"rematch":
			_apply_room_state(data)
			rematch_received.emit(room_state)
		"move":
			var slot: int = int(data.get("slot", -1))
			var is_h: bool = bool(data.get("h", true))
			var r: int = int(data.get("r", 0))
			var c: int = int(data.get("c", 0))
			move_received.emit(slot, is_h, r, c)
		"notice":
			status_changed.emit(str(data.get("message", "")))
		"error":
			room_error.emit(str(data.get("message", "Server error.")))
		"room_closed":
			var reason: String = str(data.get("message", "Host closed the room."))
			_reset_connection_state()
			disconnected_from_server.emit(reason)


func _apply_room_state(data: Dictionary) -> void:
	if data.has("room"):
		room_state = data["room"] as Dictionary
	if data.has("your_slot"):
		my_slot = int(data["your_slot"])
	in_room = not room_state.is_empty()
	room_code = str(room_state.get("code", ""))
	is_host = (my_slot == 0)


func get_slot_labels() -> Array[String]:
	var labels: Array[String] = []
	var slots: Array = room_state.get("slots", [])
	for i in range(slots.size()):
		var s: Dictionary = slots[i] as Dictionary
		var slot_type: String = str(s.get("type", "human"))
		var s_name: String = str(s.get("name", ""))
		if slot_type == "ai":
			labels.append("AI")
		elif i == my_slot:
			labels.append("%s (You)" % (s_name if not s_name.is_empty() else "You"))
		else:
			labels.append(s_name if not s_name.is_empty() else "Human")
	return labels


func get_ai_flags() -> Array[bool]:
	var flags: Array[bool] = []
	var slots: Array = room_state.get("slots", [])
	for s_var in slots:
		var s: Dictionary = s_var as Dictionary
		flags.append(str(s.get("type", "human")) == "ai")
	return flags
