extends CanvasLayer

signal start_match_requested(player_count: int, is_ai_list: Array[bool], board_rows: int, board_cols: int)
signal ui_clicked

const CUSTOM_SIZE_IDX: int = 3

var _is_online_mode: bool = false
var _player_count: int = 2
var _is_ai: Array[bool] = [false, true, true, true]
var _board_size_idx: int = 1  # Medium (5x5) default
var _custom_rows: int = GameConfig.DEFAULT_CUSTOM_ROWS
var _custom_cols: int = GameConfig.DEFAULT_CUSTOM_COLS

var _local_mode_btn: Button
var _online_mode_btn: Button
var _config_container: VBoxContainer
var _count_buttons: Array[Button] = []
var _slot_rows: Array[PanelContainer] = []
var _slot_type_buttons: Array[Button] = []
var _size_buttons: Array[Button] = []
var _custom_panel: PanelContainer
var _rows_val_label: Label
var _cols_val_label: Label
var _rows_dec_btn: Button
var _rows_inc_btn: Button
var _cols_dec_btn: Button
var _cols_inc_btn: Button
var _custom_summary_label: Label
var _start_button: Button

# Online Create/Join controls
var _online_connect_box: VBoxContainer
var _name_input: LineEdit
var _server_input: LineEdit
var _create_room_btn: Button
var _room_code_input: LineEdit
var _join_room_btn: Button

# Online Lobby controls
var _lobby_box: VBoxContainer
var _lobby_code_label: Label
var _copy_code_btn: Button
var _lobby_meta_label: Label
var _lobby_slots_vbox: VBoxContainer
var _lobby_hint_label: Label
var _lobby_start_btn: Button
var _lobby_leave_btn: Button

var _online_status_label: Label


func _ready() -> void:
	layer = 20
	_build_ui()
	_connect_network_signals()
	_refresh_ui()


func _connect_network_signals() -> void:
	NetworkManager.room_updated.connect(_on_room_updated)
	NetworkManager.room_error.connect(_on_room_error)
	NetworkManager.status_changed.connect(_on_status_changed)
	NetworkManager.disconnected_from_server.connect(_on_disconnected)


func show_status_message(msg: String, is_error: bool = false) -> void:
	if _online_status_label == null:
		return
	_online_status_label.text = msg
	_online_status_label.visible = not msg.is_empty()
	_online_status_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.45, 0.45) if is_error else GameConfig.PLAYER_COLORS[0].lightened(0.2)
	)


func _build_ui() -> void:
	var touch: bool = GameConfig.is_touch_device()
	var title_size: int = 38 if not touch else 42
	var section_size: int = 14 if not touch else 18
	var btn_min_h: float = 38.0 if not touch else 50.0

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.05, 0.07, 0.11, 0.64)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override(
		"panel",
		GameConfig.make_panel_style(GameConfig.COLOR_BG_PANEL, Color(0.28, 0.36, 0.52, 0.9), 18, 2, 24, 18)
	)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	# Title Header
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 2)
	vbox.add_child(header_box)

	var title := Label.new()
	title.text = "GRID CLASH 3D"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", GameConfig.get_bold_font())
	title.add_theme_font_size_override("font_size", title_size)
	title.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
	header_box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "3D Tabletop Dots & Boxes Strategy"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_override("font", GameConfig.get_regular_font())
	subtitle.add_theme_font_size_override("font_size", 13 if not touch else 16)
	subtitle.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
	header_box.add_child(subtitle)

	# Mode Tabs: Local Play | Live Online Room
	var mode_hb := HBoxContainer.new()
	mode_hb.add_theme_constant_override("separation", 10)
	vbox.add_child(mode_hb)

	_local_mode_btn = Button.new()
	_local_mode_btn.text = "Local Play"
	_local_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_local_mode_btn.custom_minimum_size = Vector2(0, btn_min_h)
	_local_mode_btn.focus_mode = Control.FOCUS_NONE
	_local_mode_btn.pressed.connect(func() -> void:
		if NetworkManager.in_room:
			NetworkManager.leave_room()
		_is_online_mode = false
		show_status_message("")
		ui_clicked.emit()
		_refresh_ui()
	)
	mode_hb.add_child(_local_mode_btn)

	_online_mode_btn = Button.new()
	_online_mode_btn.text = "Live Online Room"
	_online_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_mode_btn.custom_minimum_size = Vector2(0, btn_min_h)
	_online_mode_btn.focus_mode = Control.FOCUS_NONE
	_online_mode_btn.pressed.connect(func() -> void:
		_is_online_mode = true
		ui_clicked.emit()
		_refresh_ui()
	)
	mode_hb.add_child(_online_mode_btn)

	# Shared Match Config Container (Players, Slots, Board Size)
	_config_container = VBoxContainer.new()
	_config_container.add_theme_constant_override("separation", 10)
	vbox.add_child(_config_container)

	# 1. Number of Players
	_config_container.add_child(_make_section_label("PLAYERS", section_size))
	var count_hbox := HBoxContainer.new()
	count_hbox.add_theme_constant_override("separation", 10)
	_config_container.add_child(count_hbox)

	for count in [2, 3, 4]:
		var btn := Button.new()
		btn.text = "%d Players" % count
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, btn_min_h)
		btn.focus_mode = Control.FOCUS_NONE
		var c_val: int = count
		btn.pressed.connect(func() -> void:
			_player_count = c_val
			ui_clicked.emit()
			_refresh_ui()
		)
		count_hbox.add_child(btn)
		_count_buttons.append(btn)

	# 2. Player Slots (Human / AI)
	_config_container.add_child(_make_section_label("PLAYER SLOTS", section_size))
	var slots_grid := GridContainer.new()
	slots_grid.columns = 2
	slots_grid.add_theme_constant_override("h_separation", 10)
	slots_grid.add_theme_constant_override("v_separation", 8)
	_config_container.add_child(slots_grid)

	for i in range(4):
		var slot_panel := PanelContainer.new()
		slot_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var p_color: Color = GameConfig.PLAYER_COLORS[i]
		slot_panel.add_theme_stylebox_override(
			"panel",
			GameConfig.make_panel_style(GameConfig.COLOR_BG_CARD, p_color.darkened(0.35), 10, 2, 12, 6)
		)
		slots_grid.add_child(slot_panel)
		_slot_rows.append(slot_panel)

		var row_hb := HBoxContainer.new()
		row_hb.add_theme_constant_override("separation", 10)
		row_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		slot_panel.add_child(row_hb)

		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(36, 28)
		badge.add_theme_stylebox_override(
			"panel",
			GameConfig.make_button_style(p_color, p_color.lightened(0.2), 8, 1, 6, 4)
		)
		row_hb.add_child(badge)

		var badge_lbl := Label.new()
		badge_lbl.text = GameConfig.PLAYER_TAGS[i]
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		badge_lbl.add_theme_font_size_override("font_size", 14)
		badge_lbl.add_theme_color_override("font_color", Color(0.05, 0.07, 0.12))
		badge.add_child(badge_lbl)

		var name_lbl := Label.new()
		name_lbl.text = GameConfig.PLAYER_COLOR_NAMES[i]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_override("font", GameConfig.get_regular_font())
		name_lbl.add_theme_font_size_override("font_size", 14 if not touch else 17)
		name_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
		row_hb.add_child(name_lbl)

		var toggle_btn := Button.new()
		toggle_btn.custom_minimum_size = Vector2(88 if not touch else 98, 32 if not touch else 42)
		toggle_btn.focus_mode = Control.FOCUS_NONE
		var slot_idx: int = i
		toggle_btn.pressed.connect(func() -> void:
			if _is_online_mode and slot_idx == 0:
				return
			_is_ai[slot_idx] = not _is_ai[slot_idx]
			ui_clicked.emit()
			_refresh_ui()
		)
		row_hb.add_child(toggle_btn)
		_slot_type_buttons.append(toggle_btn)

	# 3. Board Size
	_config_container.add_child(_make_section_label("BOARD SIZE", section_size))
	var size_hbox := HBoxContainer.new()
	size_hbox.add_theme_constant_override("separation", 8)
	_config_container.add_child(size_hbox)

	var all_size_labels: Array[String] = GameConfig.BOARD_SIZE_LABELS.duplicate()
	all_size_labels.append("Custom")

	for i in range(all_size_labels.size()):
		var btn := Button.new()
		btn.text = all_size_labels[i]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, btn_min_h)
		btn.focus_mode = Control.FOCUS_NONE
		var s_idx: int = i
		btn.pressed.connect(func() -> void:
			_board_size_idx = s_idx
			ui_clicked.emit()
			_refresh_ui()
		)
		size_hbox.add_child(btn)
		_size_buttons.append(btn)

	# 3b. Custom Board Dimensions Row
	_custom_panel = PanelContainer.new()
	_custom_panel.visible = false
	_custom_panel.add_theme_stylebox_override(
		"panel",
		GameConfig.make_panel_style(
			GameConfig.COLOR_BG_CARD,
			GameConfig.PLAYER_COLORS[0].darkened(0.32),
			10,
			2,
			14,
			8
		)
	)
	_config_container.add_child(_custom_panel)

	var custom_hb := HBoxContainer.new()
	custom_hb.add_theme_constant_override("separation", 12)
	custom_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_custom_panel.add_child(custom_hb)

	var step_btn_w: float = 34.0 if not touch else 46.0
	var step_btn_h: float = 30.0 if not touch else 42.0

	var rows_group := HBoxContainer.new()
	rows_group.add_theme_constant_override("separation", 6)
	rows_group.alignment = BoxContainer.ALIGNMENT_CENTER
	custom_hb.add_child(rows_group)

	var rows_lbl := Label.new()
	rows_lbl.text = "Rows"
	rows_lbl.add_theme_font_override("font", GameConfig.get_regular_font())
	rows_lbl.add_theme_font_size_override("font_size", 14 if not touch else 17)
	rows_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
	rows_group.add_child(rows_lbl)

	_rows_dec_btn = _make_stepper_button("-", step_btn_w, step_btn_h, touch)
	_rows_dec_btn.pressed.connect(func() -> void:
		if _custom_rows > GameConfig.MIN_CUSTOM_DOTS:
			_custom_rows -= 1
			ui_clicked.emit()
			_refresh_ui()
	)
	rows_group.add_child(_rows_dec_btn)

	_rows_val_label = Label.new()
	_rows_val_label.custom_minimum_size = Vector2(28, 0)
	_rows_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows_val_label.add_theme_font_override("font", GameConfig.get_bold_font())
	_rows_val_label.add_theme_font_size_override("font_size", 18 if not touch else 22)
	_rows_val_label.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
	rows_group.add_child(_rows_val_label)

	_rows_inc_btn = _make_stepper_button("+", step_btn_w, step_btn_h, touch)
	_rows_inc_btn.pressed.connect(func() -> void:
		if _custom_rows < GameConfig.MAX_CUSTOM_DOTS:
			_custom_rows += 1
			ui_clicked.emit()
			_refresh_ui()
	)
	rows_group.add_child(_rows_inc_btn)

	var cross_lbl := Label.new()
	cross_lbl.text = "×"
	cross_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
	cross_lbl.add_theme_font_size_override("font_size", 17 if not touch else 20)
	cross_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
	custom_hb.add_child(cross_lbl)

	var cols_group := HBoxContainer.new()
	cols_group.add_theme_constant_override("separation", 6)
	cols_group.alignment = BoxContainer.ALIGNMENT_CENTER
	custom_hb.add_child(cols_group)

	var cols_lbl := Label.new()
	cols_lbl.text = "Cols"
	cols_lbl.add_theme_font_override("font", GameConfig.get_regular_font())
	cols_lbl.add_theme_font_size_override("font_size", 14 if not touch else 17)
	cols_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
	cols_group.add_child(cols_lbl)

	_cols_dec_btn = _make_stepper_button("-", step_btn_w, step_btn_h, touch)
	_cols_dec_btn.pressed.connect(func() -> void:
		if _custom_cols > GameConfig.MIN_CUSTOM_DOTS:
			_custom_cols -= 1
			ui_clicked.emit()
			_refresh_ui()
	)
	cols_group.add_child(_cols_dec_btn)

	_cols_val_label = Label.new()
	_cols_val_label.custom_minimum_size = Vector2(28, 0)
	_cols_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cols_val_label.add_theme_font_override("font", GameConfig.get_bold_font())
	_cols_val_label.add_theme_font_size_override("font_size", 18 if not touch else 22)
	_cols_val_label.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
	cols_group.add_child(_cols_val_label)

	_cols_inc_btn = _make_stepper_button("+", step_btn_w, step_btn_h, touch)
	_cols_inc_btn.pressed.connect(func() -> void:
		if _custom_cols < GameConfig.MAX_CUSTOM_DOTS:
			_custom_cols += 1
			ui_clicked.emit()
			_refresh_ui()
	)
	cols_group.add_child(_cols_inc_btn)

	_custom_summary_label = Label.new()
	_custom_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_custom_summary_label.add_theme_font_override("font", GameConfig.get_regular_font())
	_custom_summary_label.add_theme_font_size_override("font_size", 13 if not touch else 16)
	_custom_summary_label.add_theme_color_override("font_color", GameConfig.PLAYER_COLORS[0].lightened(0.25))
	custom_hb.add_child(_custom_summary_label)

	# 4a. Local Start Button
	_start_button = Button.new()
	_start_button.text = "START GAME"
	_start_button.custom_minimum_size = Vector2(0, 46 if not touch else 60)
	_start_button.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_start_button,
		GameConfig.COLOR_ACCENT_BTN,
		GameConfig.COLOR_ACCENT_BTN_HOVER,
		GameConfig.COLOR_ACCENT_BTN_PRESSED,
		Color(0.30, 0.90, 1.0),
		20 if not touch else 24,
		true
	)
	_start_button.pressed.connect(_on_start_pressed)
	vbox.add_child(_start_button)

	# 4b. Online Create / Join Controls
	_online_connect_box = VBoxContainer.new()
	_online_connect_box.add_theme_constant_override("separation", 8)
	_online_connect_box.visible = false
	vbox.add_child(_online_connect_box)

	_online_connect_box.add_child(_make_section_label("ONLINE CONNECTION", section_size))

	var creds_hb := HBoxContainer.new()
	creds_hb.add_theme_constant_override("separation", 8)
	_online_connect_box.add_child(creds_hb)

	_name_input = _make_line_edit("Your Name", NetworkManager.player_name, touch)
	_name_input.custom_minimum_size = Vector2(160, btn_min_h)
	creds_hb.add_child(_name_input)

	_server_input = _make_line_edit("ws://localhost:8080 or wss://...", NetworkManager.server_url, touch)
	_server_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_server_input.custom_minimum_size = Vector2(0, btn_min_h)
	creds_hb.add_child(_server_input)

	_create_room_btn = Button.new()
	_create_room_btn.text = "CREATE LIVE ROOM"
	_create_room_btn.custom_minimum_size = Vector2(0, 44 if not touch else 56)
	_create_room_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_create_room_btn,
		GameConfig.COLOR_ACCENT_BTN,
		GameConfig.COLOR_ACCENT_BTN_HOVER,
		GameConfig.COLOR_ACCENT_BTN_PRESSED,
		Color(0.30, 0.90, 1.0),
		18 if not touch else 22,
		true
	)
	_create_room_btn.pressed.connect(_on_create_room_pressed)
	_online_connect_box.add_child(_create_room_btn)

	var join_hb := HBoxContainer.new()
	join_hb.add_theme_constant_override("separation", 8)
	_online_connect_box.add_child(join_hb)

	_room_code_input = _make_line_edit("Enter Room Code (e.g. A7K9P)", "", touch)
	_room_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_code_input.custom_minimum_size = Vector2(0, btn_min_h)
	_room_code_input.max_length = 8
	join_hb.add_child(_room_code_input)

	_join_room_btn = Button.new()
	_join_room_btn.text = "JOIN ROOM"
	_join_room_btn.custom_minimum_size = Vector2(140 if not touch else 160, btn_min_h)
	_join_room_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_join_room_btn,
		Color(0.18, 0.30, 0.44),
		Color(0.24, 0.40, 0.56),
		Color(0.12, 0.22, 0.34),
		GameConfig.PLAYER_COLORS[0],
		16 if not touch else 20,
		true
	)
	_join_room_btn.pressed.connect(_on_join_room_pressed)
	join_hb.add_child(_join_room_btn)

	# 4c. Live Room Lobby View
	_lobby_box = VBoxContainer.new()
	_lobby_box.add_theme_constant_override("separation", 10)
	_lobby_box.visible = false
	vbox.add_child(_lobby_box)

	var code_panel := PanelContainer.new()
	code_panel.add_theme_stylebox_override(
		"panel",
		GameConfig.make_panel_style(GameConfig.COLOR_BG_CARD, GameConfig.PLAYER_COLORS[0], 12, 2, 16, 12)
	)
	_lobby_box.add_child(code_panel)

	var code_hb := HBoxContainer.new()
	code_hb.add_theme_constant_override("separation", 12)
	code_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	code_panel.add_child(code_hb)

	_lobby_code_label = Label.new()
	_lobby_code_label.text = "ROOM: -----"
	_lobby_code_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_code_label.add_theme_font_override("font", GameConfig.get_bold_font())
	_lobby_code_label.add_theme_font_size_override("font_size", 24 if not touch else 28)
	_lobby_code_label.add_theme_color_override("font_color", GameConfig.PLAYER_COLORS[0].lightened(0.2))
	code_hb.add_child(_lobby_code_label)

	_copy_code_btn = Button.new()
	_copy_code_btn.text = "Copy Code"
	_copy_code_btn.custom_minimum_size = Vector2(118, 36 if not touch else 46)
	_copy_code_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_copy_code_btn,
		Color(0.14, 0.30, 0.42),
		Color(0.18, 0.40, 0.54),
		Color(0.10, 0.22, 0.32),
		GameConfig.PLAYER_COLORS[0],
		14 if not touch else 18,
		true
	)
	_copy_code_btn.pressed.connect(func() -> void:
		if not NetworkManager.room_code.is_empty():
			DisplayServer.clipboard_set(NetworkManager.room_code)
			show_status_message("Room code %s copied to clipboard!" % NetworkManager.room_code, false)
			ui_clicked.emit()
	)
	code_hb.add_child(_copy_code_btn)

	_lobby_meta_label = Label.new()
	_lobby_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_meta_label.add_theme_font_override("font", GameConfig.get_regular_font())
	_lobby_meta_label.add_theme_font_size_override("font_size", 14 if not touch else 17)
	_lobby_meta_label.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
	_lobby_box.add_child(_lobby_meta_label)

	_lobby_slots_vbox = VBoxContainer.new()
	_lobby_slots_vbox.add_theme_constant_override("separation", 8)
	_lobby_box.add_child(_lobby_slots_vbox)

	_lobby_hint_label = Label.new()
	_lobby_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lobby_hint_label.add_theme_font_override("font", GameConfig.get_regular_font())
	_lobby_hint_label.add_theme_font_size_override("font_size", 13 if not touch else 16)
	_lobby_hint_label.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
	_lobby_box.add_child(_lobby_hint_label)

	var lobby_btns := HBoxContainer.new()
	lobby_btns.add_theme_constant_override("separation", 10)
	_lobby_box.add_child(lobby_btns)

	_lobby_start_btn = Button.new()
	_lobby_start_btn.text = "START LIVE MATCH"
	_lobby_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_start_btn.custom_minimum_size = Vector2(0, 46 if not touch else 58)
	_lobby_start_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_lobby_start_btn,
		GameConfig.COLOR_ACCENT_BTN,
		GameConfig.COLOR_ACCENT_BTN_HOVER,
		GameConfig.COLOR_ACCENT_BTN_PRESSED,
		Color(0.30, 0.90, 1.0),
		18 if not touch else 22,
		true
	)
	_lobby_start_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		NetworkManager.start_online_match()
	)
	lobby_btns.add_child(_lobby_start_btn)

	_lobby_leave_btn = Button.new()
	_lobby_leave_btn.text = "Leave Room"
	_lobby_leave_btn.custom_minimum_size = Vector2(130, 46 if not touch else 58)
	_lobby_leave_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_lobby_leave_btn,
		Color(0.28, 0.14, 0.18),
		Color(0.38, 0.18, 0.24),
		Color(0.20, 0.10, 0.14),
		Color(1.0, 0.42, 0.42),
		16 if not touch else 20,
		true
	)
	_lobby_leave_btn.pressed.connect(func() -> void:
		ui_clicked.emit()
		NetworkManager.leave_room()
		show_status_message("Left room.", false)
		_refresh_ui()
	)
	lobby_btns.add_child(_lobby_leave_btn)

	# Shared Online Status / Error Label
	_online_status_label = Label.new()
	_online_status_label.text = ""
	_online_status_label.visible = false
	_online_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_online_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_online_status_label.add_theme_font_override("font", GameConfig.get_regular_font())
	_online_status_label.add_theme_font_size_override("font_size", 13 if not touch else 16)
	vbox.add_child(_online_status_label)


func _make_line_edit(placeholder: String, initial_text: String, touch: bool) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.text = initial_text
	le.add_theme_font_override("font", GameConfig.get_regular_font())
	le.add_theme_font_size_override("font_size", 14 if not touch else 18)
	le.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
	le.add_theme_color_override("font_placeholder_color", GameConfig.COLOR_TEXT_MUTED)
	le.add_theme_stylebox_override(
		"normal",
		GameConfig.make_button_style(Color(0.08, 0.11, 0.17), GameConfig.COLOR_BORDER_SUBTLE, 8, 1, 10, 6)
	)
	le.add_theme_stylebox_override(
		"focus",
		GameConfig.make_button_style(Color(0.10, 0.14, 0.22), GameConfig.PLAYER_COLORS[0], 8, 2, 10, 6)
	)
	return le


func _make_stepper_button(symbol: String, w: float, h: float, touch: bool) -> Button:
	var btn := Button.new()
	btn.text = symbol
	btn.custom_minimum_size = Vector2(w, h)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", GameConfig.get_bold_font())
	btn.add_theme_font_size_override("font_size", 18 if not touch else 22)
	btn.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.40, 0.46, 0.56, 0.65))
	btn.add_theme_stylebox_override("normal", GameConfig.make_button_style(Color(0.14, 0.20, 0.30), Color(0.28, 0.40, 0.56), 8, 1, 4, 2))
	btn.add_theme_stylebox_override("hover", GameConfig.make_button_style(Color(0.18, 0.34, 0.48), GameConfig.PLAYER_COLORS[0], 8, 1, 4, 2))
	btn.add_theme_stylebox_override("pressed", GameConfig.make_button_style(Color(0.10, 0.24, 0.36), GameConfig.PLAYER_COLORS[0], 8, 1, 4, 2))
	btn.add_theme_stylebox_override("disabled", GameConfig.make_button_style(Color(0.08, 0.11, 0.16, 0.75), Color(0.18, 0.22, 0.30, 0.6), 8, 1, 4, 2))
	return btn


func _make_section_label(text: String, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", GameConfig.get_bold_font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
	return lbl


func _refresh_ui() -> void:
	var touch: bool = GameConfig.is_touch_device()
	var btn_font: int = 15 if not touch else 19
	var in_lobby: bool = _is_online_mode and NetworkManager.in_room

	# Mode tab styling
	_apply_toggle_style(_local_mode_btn, not _is_online_mode, btn_font)
	_apply_toggle_style(_online_mode_btn, _is_online_mode, btn_font)

	_config_container.visible = not in_lobby
	_start_button.visible = not _is_online_mode
	_online_connect_box.visible = _is_online_mode and not in_lobby
	_lobby_box.visible = in_lobby

	if in_lobby:
		_refresh_lobby_ui()
		return

	for i in range(_count_buttons.size()):
		_apply_toggle_style(_count_buttons[i], (i + 2) == _player_count, btn_font)

	for i in range(4):
		_slot_rows[i].visible = i < _player_count
		var is_ai_slot: bool = false if (_is_online_mode and i == 0) else _is_ai[i]
		var btn: Button = _slot_type_buttons[i]
		if _is_online_mode and i == 0:
			btn.text = "Host"
			btn.disabled = true
			GameConfig.apply_button_theme(
				btn,
				Color(0.11, 0.28, 0.34),
				Color(0.11, 0.28, 0.34),
				Color(0.11, 0.28, 0.34),
				Color(0.22, 0.80, 0.92),
				14 if not touch else 18,
				true
			)
		else:
			btn.disabled = false
			btn.text = "AI" if is_ai_slot else "Human"
			if is_ai_slot:
				GameConfig.apply_button_theme(
					btn,
					Color(0.20, 0.16, 0.32),
					Color(0.28, 0.22, 0.44),
					Color(0.16, 0.12, 0.26),
					Color(0.60, 0.46, 0.90),
					14 if not touch else 18,
					true
				)
			else:
				GameConfig.apply_button_theme(
					btn,
					Color(0.11, 0.28, 0.34),
					Color(0.15, 0.36, 0.44),
					Color(0.09, 0.22, 0.28),
					Color(0.22, 0.80, 0.92),
					14 if not touch else 18,
					true
				)

	var size_font: int = 14 if not touch else 18
	for i in range(_size_buttons.size()):
		_apply_toggle_style(_size_buttons[i], i == _board_size_idx, size_font)

	_custom_panel.visible = (_board_size_idx == CUSTOM_SIZE_IDX)
	_rows_val_label.text = str(_custom_rows)
	_cols_val_label.text = str(_custom_cols)
	_rows_dec_btn.disabled = _custom_rows <= GameConfig.MIN_CUSTOM_DOTS
	_rows_inc_btn.disabled = _custom_rows >= GameConfig.MAX_CUSTOM_DOTS
	_cols_dec_btn.disabled = _custom_cols <= GameConfig.MIN_CUSTOM_DOTS
	_cols_inc_btn.disabled = _custom_cols >= GameConfig.MAX_CUSTOM_DOTS
	var box_total: int = (_custom_rows - 1) * (_custom_cols - 1)
	_custom_summary_label.text = "%d×%d dots (%d boxes)" % [_custom_rows, _custom_cols, box_total]


func _refresh_lobby_ui() -> void:
	var touch: bool = GameConfig.is_touch_device()
	var state: Dictionary = NetworkManager.room_state
	var code: String = str(state.get("code", "-----"))
	var rows: int = int(state.get("board_rows", 5))
	var cols: int = int(state.get("board_cols", 5))
	var p_count: int = int(state.get("player_count", 2))
	var slots: Array = state.get("slots", [])

	_lobby_code_label.text = "ROOM: %s" % code
	_lobby_meta_label.text = "Board: %d×%d dots (%d boxes)  •  %d Players" % [rows, cols, (rows - 1) * (cols - 1), p_count]

	for child in _lobby_slots_vbox.get_children():
		child.queue_free()

	var open_human_slots: int = 0
	for i in range(slots.size()):
		var s: Dictionary = slots[i] as Dictionary
		var p_color: Color = GameConfig.PLAYER_COLORS[i]
		var slot_type: String = str(s.get("type", "human"))
		var is_conn: bool = bool(s.get("connected", false))
		var s_name: String = str(s.get("name", ""))

		if slot_type == "human" and not is_conn:
			open_human_slots += 1

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override(
			"panel",
			GameConfig.make_panel_style(GameConfig.COLOR_BG_CARD, p_color.darkened(0.25 if is_conn or slot_type == "ai" else 0.55), 10, 2, 12, 8)
		)
		_lobby_slots_vbox.add_child(row_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		row_panel.add_child(hb)

		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(38, 30)
		badge.add_theme_stylebox_override("panel", GameConfig.make_button_style(p_color, p_color.lightened(0.2), 8, 1, 6, 4))
		hb.add_child(badge)

		var tag_lbl := Label.new()
		tag_lbl.text = GameConfig.PLAYER_TAGS[i]
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		tag_lbl.add_theme_font_size_override("font_size", 14)
		tag_lbl.add_theme_color_override("font_color", Color(0.05, 0.07, 0.12))
		badge.add_child(tag_lbl)

		var label_text: String = ""
		var status_text: String = ""
		var status_col: Color = GameConfig.COLOR_TEXT_MUTED
		if slot_type == "ai":
			label_text = "AI Bot (%s)" % GameConfig.PLAYER_COLOR_NAMES[i]
			status_text = "READY"
			status_col = Color(0.70, 0.56, 1.0)
		elif is_conn:
			var suffix: String = " (You)" if i == NetworkManager.my_slot else ""
			var host_tag: String = " • HOST" if i == 0 else ""
			label_text = "%s%s" % [s_name, suffix]
			status_text = "CONNECTED%s" % host_tag
			status_col = Color(0.32, 0.92, 0.62)
		else:
			label_text = "Open Human Slot"
			status_text = "WAITING..."
			status_col = Color(1.0, 0.78, 0.30)

		var name_lbl := Label.new()
		name_lbl.text = label_text
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_override("font", GameConfig.get_bold_font() if is_conn else GameConfig.get_regular_font())
		name_lbl.add_theme_font_size_override("font_size", 15 if not touch else 18)
		name_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY if is_conn or slot_type == "ai" else GameConfig.COLOR_TEXT_MUTED)
		hb.add_child(name_lbl)

		var st_lbl := Label.new()
		st_lbl.text = status_text
		st_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		st_lbl.add_theme_font_size_override("font_size", 12 if not touch else 15)
		st_lbl.add_theme_color_override("font_color", status_col)
		hb.add_child(st_lbl)

	if NetworkManager.is_host:
		_lobby_start_btn.visible = true
		if open_human_slots > 0:
			_lobby_hint_label.text = "Share the room code with friends. Starting early fills %d open slot(s) with AI." % open_human_slots
		else:
			_lobby_hint_label.text = "All slots are ready! Click Start Live Match to begin."
	else:
		_lobby_start_btn.visible = false
		_lobby_hint_label.text = "Connected as %s. Waiting for the host to start the match..." % GameConfig.PLAYER_TAGS[max(0, NetworkManager.my_slot)]


func _apply_toggle_style(btn: Button, is_sel: bool, font_size: int) -> void:
	if is_sel:
		GameConfig.apply_button_theme(
			btn,
			Color(0.14, 0.34, 0.48),
			Color(0.18, 0.42, 0.58),
			Color(0.10, 0.26, 0.38),
			GameConfig.PLAYER_COLORS[0],
			font_size,
			true
		)
	else:
		GameConfig.apply_button_theme(
			btn,
			GameConfig.COLOR_BG_CARD,
			Color(0.16, 0.21, 0.30),
			Color(0.09, 0.12, 0.18),
			GameConfig.COLOR_BORDER_SUBTLE,
			font_size,
			false
		)


func _get_selected_board_dims() -> Vector2i:
	if _board_size_idx < GameConfig.BOARD_SIZES.size():
		var preset_dots: int = GameConfig.BOARD_SIZES[_board_size_idx]
		return Vector2i(preset_dots, preset_dots)
	return Vector2i(_custom_rows, _custom_cols)


func _on_start_pressed() -> void:
	ui_clicked.emit()
	var active_ai: Array[bool] = []
	for i in range(_player_count):
		active_ai.append(_is_ai[i])
	var dims: Vector2i = _get_selected_board_dims()
	start_match_requested.emit(_player_count, active_ai, dims.x, dims.y)


func _on_create_room_pressed() -> void:
	ui_clicked.emit()
	var active_ai: Array[bool] = []
	for i in range(_player_count):
		active_ai.append(false if i == 0 else _is_ai[i])
	var dims: Vector2i = _get_selected_board_dims()
	show_status_message("Creating live room...", false)
	NetworkManager.create_room(_server_input.text, _name_input.text, _player_count, active_ai, dims.x, dims.y)


func _on_join_room_pressed() -> void:
	ui_clicked.emit()
	show_status_message("Joining room %s..." % _room_code_input.text.strip_edges().to_upper(), false)
	NetworkManager.join_room(_server_input.text, _name_input.text, _room_code_input.text)


func _on_room_updated(_state: Dictionary) -> void:
	_is_online_mode = true
	show_status_message("", false)
	_refresh_ui()


func _on_room_error(message: String) -> void:
	show_status_message(message, true)
	_refresh_ui()


func _on_status_changed(message: String) -> void:
	if visible:
		show_status_message(message, false)


func _on_disconnected(reason: String) -> void:
	show_status_message(reason, true)
	_refresh_ui()
