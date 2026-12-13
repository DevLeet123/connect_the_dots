extends Node3D

@export var ai_think_delay: float = 0.5

@onready var camera_3d: Camera3D = $Camera3D
@onready var pedestal_deck: MeshInstance3D = $BoardPedestal/TopDeck
@onready var pedestal_trim: MeshInstance3D = $BoardPedestal/BevelTrim
@onready var pedestal_plinth: MeshInstance3D = $BoardPedestal/PlinthBase
@onready var game_board: Node3D = $GameBoard
@onready var audio_manager: Node = $AudioManager
@onready var setup_menu: CanvasLayer = $SetupMenu
@onready var hud: CanvasLayer = $HUD
@onready var game_over_ui: CanvasLayer = $GameOver

const CAMERA_TILT_DEGREES: float = 5.0
const CAMERA_LOOK_TARGET: Vector3 = Vector3(0.0, -0.05, -0.06)

var logic := BoardLogic.new()
var player_count: int = 2
var is_ai_list: Array[bool] = [false, true]
var player_labels: Array[String] = []
var board_rows: int = 5
var board_cols: int = 5
var _trim_size: Vector2 = Vector2(5.68, 5.68)
var scores: Array[int] = [0, 0, 0, 0]
var current_player: int = 0
var match_active: bool = false
var _match_generation: int = 0

var is_online_match: bool = false
var local_slot: int = -1
var is_online_host: bool = false


func _ready() -> void:
	get_viewport().size_changed.connect(_frame_camera)
	game_board.edge_clicked.connect(_on_human_edge_clicked)
	game_board.edge_hovered.connect(_on_edge_hovered)

	setup_menu.start_match_requested.connect(_on_start_match_requested)
	setup_menu.ui_clicked.connect(func() -> void: audio_manager.play_ui())

	hud.mute_toggled.connect(_on_mute_toggled)
	hud.menu_requested.connect(_on_menu_requested)

	game_over_ui.play_again_requested.connect(_on_play_again_requested)
	game_over_ui.change_setup_requested.connect(_on_change_setup_requested)

	NetworkManager.match_started.connect(_on_online_match_started)
	NetworkManager.rematch_received.connect(_on_online_match_started)
	NetworkManager.move_received.connect(_on_network_move_received)
	NetworkManager.room_updated.connect(_on_online_room_updated)
	NetworkManager.disconnected_from_server.connect(_on_network_disconnected)

	# Build default 5x5 tabletop in the background behind the setup menu
	game_board.build_board(5, 5)
	_update_pedestal_and_camera()
	game_board.set_interactive(false, GameConfig.PLAYER_COLORS[0])

	hud.visible = false
	game_over_ui.visible = false
	setup_menu.visible = true


func _on_start_match_requested(p_count: int, ai_flags: Array[bool], rows: int, cols: int) -> void:
	is_online_match = false
	local_slot = -1
	is_online_host = false
	player_count = p_count
	is_ai_list = ai_flags.duplicate()
	player_labels = []
	board_rows = rows
	board_cols = cols
	_start_match()


func _on_online_match_started(state: Dictionary) -> void:
	is_online_match = true
	local_slot = NetworkManager.my_slot
	is_online_host = NetworkManager.is_host
	player_count = int(state.get("player_count", 2))
	board_rows = int(state.get("board_rows", 5))
	board_cols = int(state.get("board_cols", 5))
	is_ai_list = NetworkManager.get_ai_flags()
	player_labels = NetworkManager.get_slot_labels()
	_start_match()


func _on_online_room_updated(_state: Dictionary) -> void:
	if not is_online_match or not match_active:
		return
	var updated_ai: Array[bool] = NetworkManager.get_ai_flags()
	if updated_ai.size() == player_count:
		is_ai_list = updated_ai
	player_labels = NetworkManager.get_slot_labels()
	hud.update_player_labels(player_labels)
	# If the active player disconnected and became AI, let the host take over immediately
	if is_ai_list[current_player] and is_online_host:
		_begin_turn()


func _on_network_disconnected(reason: String) -> void:
	if not is_online_match:
		return
	is_online_match = false
	match_active = false
	_match_generation += 1
	game_board.set_interactive(false, GameConfig.PLAYER_COLORS[0])
	hud.visible = false
	game_over_ui.visible = false
	setup_menu.visible = true
	setup_menu.show_status_message(reason, true)


func _start_match() -> void:
	_match_generation += 1
	match_active = true
	current_player = 0
	scores = [0, 0, 0, 0]

	logic.reset(board_rows, board_cols)
	game_board.build_board(board_rows, board_cols)
	_update_pedestal_and_camera()

	setup_menu.visible = false
	game_over_ui.visible = false
	hud.visible = true
	hud.configure_players(
		player_count,
		is_ai_list,
		player_labels,
		NetworkManager.room_code if is_online_match else ""
	)
	hud.set_muted_display(audio_manager.is_muted())

	_begin_turn()


func _update_pedestal_and_camera() -> void:
	var footprint: Vector2 = game_board.get_board_footprint()
	var cell_spacing: float = game_board.get_cell_spacing()
	var deck_margin: float = clampf(cell_spacing * 0.96, 0.72, 1.15)
	var deck_w: float = footprint.x + deck_margin
	var deck_d: float = footprint.y + deck_margin
	var trim_w: float = deck_w + 0.32
	var trim_d: float = deck_d + 0.32
	var plinth_w: float = maxf(0.8, deck_w - 0.40)
	var plinth_d: float = maxf(0.8, deck_d - 0.40)

	var deck_mesh: BoxMesh = pedestal_deck.mesh as BoxMesh
	if deck_mesh != null:
		deck_mesh.size = Vector3(deck_w, deck_mesh.size.y, deck_d)
	var trim_mesh: BoxMesh = pedestal_trim.mesh as BoxMesh
	if trim_mesh != null:
		trim_mesh.size = Vector3(trim_w, trim_mesh.size.y, trim_d)
	var plinth_mesh: BoxMesh = pedestal_plinth.mesh as BoxMesh
	if plinth_mesh != null:
		plinth_mesh.size = Vector3(plinth_w, plinth_mesh.size.y, plinth_d)

	_trim_size = Vector2(trim_w, trim_d)
	_frame_camera()


func _frame_camera() -> void:
	if camera_3d == null:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = 16.0 / 9.0
	if vp_size.y > 1.0:
		aspect = clampf(vp_size.x / vp_size.y, 0.45, 2.5)

	var tilt_rad: float = deg_to_rad(CAMERA_TILT_DEGREES)
	var dir: Vector3 = Vector3(0.0, cos(tilt_rad), sin(tilt_rad)).normalized()
	var tan_half_v: float = tan(deg_to_rad(camera_3d.fov * 0.5))
	var tan_half_h: float = tan_half_v * aspect

	var half_w: float = _trim_size.x * 0.5
	var half_d: float = _trim_size.y * 0.5
	var tz: float = CAMERA_LOOK_TARGET.z

	var margin_x: float = 0.88
	var margin_y_top: float = 0.70
	var margin_y_bot: float = 0.75

	var dist_h: float = (half_w / (margin_x * tan_half_h)) + (half_d - tz) * dir.z
	var dist_v_top: float = (half_d + tz) * (dir.y / (margin_y_top * tan_half_v) - dir.z)
	var dist_v_bot: float = (half_d - tz) * (dir.y / (margin_y_bot * tan_half_v) + dir.z)
	var dist: float = maxf(maxf(dist_h, maxf(dist_v_top, dist_v_bot)), 7.0)

	camera_3d.position = CAMERA_LOOK_TARGET + dir * dist
	camera_3d.look_at(CAMERA_LOOK_TARGET, Vector3.UP)


func _begin_turn() -> void:
	if not match_active:
		return
	var is_ai_turn: bool = is_ai_list[current_player]
	var active_color: Color = GameConfig.PLAYER_COLORS[current_player]
	var active_name: String = player_labels[current_player] if current_player < player_labels.size() else ""
	hud.update_state(scores, current_player, is_ai_turn, is_online_match, local_slot, active_name)

	if is_ai_turn:
		game_board.set_interactive(false, active_color)
		if (not is_online_match) or is_online_host:
			_schedule_ai_move(_match_generation)
	elif is_online_match:
		game_board.set_interactive(current_player == local_slot, active_color)
	else:
		game_board.set_interactive(true, active_color)


func _schedule_ai_move(gen: int) -> void:
	await get_tree().create_timer(ai_think_delay).timeout
	if not is_inside_tree() or not match_active or gen != _match_generation:
		return
	if not is_ai_list[current_player]:
		return

	var move: Dictionary = logic.choose_ai_move()
	if move.is_empty():
		return
	if is_online_match:
		if is_online_host:
			NetworkManager.send_move(current_player, bool(move["h"]), int(move["r"]), int(move["c"]))
	else:
		_execute_move(bool(move["h"]), int(move["r"]), int(move["c"]))


func _on_edge_hovered(_is_h: bool, _row: int, _col: int) -> void:
	if not match_active or is_ai_list[current_player]:
		return
	if is_online_match and current_player != local_slot:
		return
	audio_manager.play_hover()


func _on_human_edge_clicked(is_h: bool, row: int, col: int) -> void:
	if not match_active or is_ai_list[current_player]:
		return
	if logic.is_edge_claimed(is_h, row, col):
		return
	if is_online_match:
		if current_player != local_slot:
			return
		# Lock board briefly while move round-trips through the room server
		game_board.set_interactive(false, GameConfig.PLAYER_COLORS[current_player])
		NetworkManager.send_move(local_slot, is_h, row, col)
		return
	_execute_move(is_h, row, col)


func _on_network_move_received(slot: int, is_h: bool, row: int, col: int) -> void:
	if not is_online_match or not match_active:
		return
	if slot != current_player:
		return
	if logic.is_edge_claimed(is_h, row, col):
		return
	_execute_move(is_h, row, col)


func _execute_move(is_h: bool, row: int, col: int) -> void:
	var completed: Array[Vector2i] = logic.claim_edge(is_h, row, col, current_player)
	game_board.place_rod(is_h, row, col, current_player)
	audio_manager.play_place()

	if not completed.is_empty():
		for box in completed:
			game_board.place_box_tile(box.x, box.y, current_player)
		scores[current_player] += completed.size()
		audio_manager.play_score(completed.size())
		if not logic.is_game_over():
			hud.show_bonus_banner(current_player, completed.size())

	if logic.is_game_over():
		_finish_match()
		return

	if completed.is_empty():
		current_player = (current_player + 1) % player_count

	_begin_turn()


func _finish_match() -> void:
	match_active = false
	_match_generation += 1
	game_board.set_interactive(false, GameConfig.PLAYER_COLORS[current_player])
	hud.update_state(scores, current_player, false, is_online_match, local_slot)
	hud.set_match_over()
	audio_manager.play_win()

	var gen: int = _match_generation
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree() or gen != _match_generation:
		return
	game_over_ui.show_results(
		player_count,
		is_ai_list,
		scores,
		logic.total_boxes,
		is_online_match,
		is_online_host,
		player_labels
	)


func _on_mute_toggled() -> void:
	var muted: bool = audio_manager.toggle_mute()
	hud.set_muted_display(muted)


func _on_menu_requested() -> void:
	audio_manager.play_ui()
	if is_online_match:
		NetworkManager.leave_room()
		is_online_match = false
	match_active = false
	_match_generation += 1
	game_board.set_interactive(false, GameConfig.PLAYER_COLORS[0])
	hud.visible = false
	game_over_ui.visible = false
	setup_menu.visible = true


func _on_play_again_requested() -> void:
	audio_manager.play_ui()
	if is_online_match:
		if is_online_host:
			NetworkManager.request_rematch()
		return
	_start_match()


func _on_change_setup_requested() -> void:
	audio_manager.play_ui()
	if is_online_match:
		NetworkManager.leave_room()
		is_online_match = false
	match_active = false
	_match_generation += 1
	game_board.set_interactive(false, GameConfig.PLAYER_COLORS[0])
	hud.visible = false
	game_over_ui.visible = false
	setup_menu.visible = true
