extends CanvasLayer

signal mute_toggled
signal menu_requested

var _player_cards: Array[PanelContainer] = []
var _player_score_labels: Array[Label] = []
var _player_type_labels: Array[Label] = []
var _player_turn_dots: Array[ColorRect] = []
var _player_count: int = 2
var _room_code: String = ""

var _room_btn: Button
var _mute_btn: Button
var _menu_btn: Button
var _status_panel: PanelContainer
var _status_label: Label
var _bonus_label: Label
var _bonus_tween: Tween


func _ready() -> void:
	layer = 10
	_build_ui()


func _build_ui() -> void:
	var touch: bool = GameConfig.is_touch_device()

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_margin.add_theme_constant_override("margin_left", 20)
	root_margin.add_theme_constant_override("margin_right", 20)
	root_margin.add_theme_constant_override("margin_top", 16)
	root_margin.add_theme_constant_override("margin_bottom", 18)
	add_child(root_margin)

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_margin.add_child(layout)

	# Top Bar: Player Score Cards (centered/left) + Controls (right)
	var top_bar := HBoxContainer.new()
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_theme_constant_override("separation", 12)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(top_bar)

	if touch:
		var left_pad := Control.new()
		left_pad.custom_minimum_size = Vector2(56, 0)
		left_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.add_child(left_pad)

	var players_hbox := HBoxContainer.new()
	players_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	players_hbox.add_theme_constant_override("separation", 10)
	players_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(players_hbox)

	for i in range(4):
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(148 if not touch else 160, 56 if not touch else 68)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		players_hbox.add_child(card)
		_player_cards.append(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hb)

		var p_color: Color = GameConfig.PLAYER_COLORS[i]
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(36, 36)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override(
			"panel",
			GameConfig.make_button_style(p_color, p_color.lightened(0.25), 8, 1, 4, 4)
		)
		hb.add_child(badge)

		var tag_lbl := Label.new()
		tag_lbl.text = GameConfig.PLAYER_TAGS[i]
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		tag_lbl.add_theme_font_size_override("font_size", 15 if not touch else 18)
		tag_lbl.add_theme_color_override("font_color", Color(0.05, 0.07, 0.12))
		badge.add_child(tag_lbl)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 0)
		info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(info_vb)

		var type_lbl := Label.new()
		type_lbl.text = "Human"
		type_lbl.clip_text = true
		type_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		type_lbl.add_theme_font_override("font", GameConfig.get_regular_font())
		type_lbl.add_theme_font_size_override("font_size", 13 if not touch else 16)
		type_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
		info_vb.add_child(type_lbl)
		_player_type_labels.append(type_lbl)

		var turn_bar := ColorRect.new()
		turn_bar.custom_minimum_size = Vector2(36, 3)
		turn_bar.color = p_color
		turn_bar.visible = false
		turn_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_vb.add_child(turn_bar)
		_player_turn_dots.append(turn_bar)

		var score_lbl := Label.new()
		score_lbl.text = "0"
		score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		score_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		score_lbl.add_theme_font_size_override("font_size", 24 if not touch else 28)
		score_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
		hb.add_child(score_lbl)
		_player_score_labels.append(score_lbl)

	# Right Utility Buttons
	var controls_hb := HBoxContainer.new()
	controls_hb.add_theme_constant_override("separation", 8)
	controls_hb.mouse_filter = Control.MOUSE_FILTER_PASS
	top_bar.add_child(controls_hb)

	var btn_h: float = 46.0 if not touch else 64.0
	var btn_font: int = 15 if not touch else 20

	_room_btn = Button.new()
	_room_btn.text = "Room: -----"
	_room_btn.visible = false
	_room_btn.custom_minimum_size = Vector2(128 if not touch else 148, btn_h)
	_room_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_room_btn,
		Color(0.11, 0.24, 0.34),
		Color(0.16, 0.34, 0.46),
		Color(0.08, 0.18, 0.26),
		GameConfig.PLAYER_COLORS[0],
		14 if not touch else 18,
		true
	)
	_room_btn.pressed.connect(func() -> void:
		if not _room_code.is_empty():
			DisplayServer.clipboard_set(_room_code)
			_room_btn.text = "Copied!"
			await get_tree().create_timer(1.1).timeout
			if is_inside_tree() and not _room_code.is_empty():
				_room_btn.text = "Room: %s" % _room_code
	)
	controls_hb.add_child(_room_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "Sound: ON"
	_mute_btn.custom_minimum_size = Vector2(106 if not touch else 124, btn_h)
	_mute_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_mute_btn,
		GameConfig.COLOR_BG_CARD,
		Color(0.18, 0.23, 0.34),
		Color(0.10, 0.13, 0.20),
		GameConfig.COLOR_BORDER_SUBTLE,
		btn_font,
		true
	)
	_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	controls_hb.add_child(_mute_btn)

	_menu_btn = Button.new()
	_menu_btn.text = "Menu"
	_menu_btn.custom_minimum_size = Vector2(88 if not touch else 104, btn_h)
	_menu_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_menu_btn,
		GameConfig.COLOR_BG_CARD,
		Color(0.22, 0.25, 0.36),
		Color(0.12, 0.14, 0.22),
		GameConfig.COLOR_BORDER_SUBTLE,
		btn_font,
		true
	)
	_menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	controls_hb.add_child(_menu_btn)

	# Middle Spacer
	var middle_spacer := Control.new()
	middle_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(middle_spacer)

	# Bonus / Extra Turn Floating Banner
	_bonus_label = Label.new()
	_bonus_label.text = ""
	_bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bonus_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bonus_label.add_theme_font_override("font", GameConfig.get_bold_font())
	_bonus_label.add_theme_font_size_override("font_size", 24 if not touch else 28)
	_bonus_label.add_theme_constant_override("outline_size", 4)
	_bonus_label.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.92))
	_bonus_label.modulate = Color(1, 1, 1, 0)
	layout.add_child(_bonus_label)

	# Bottom Turn Status Pill
	var bottom_center := CenterContainer.new()
	bottom_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(bottom_center)

	_status_panel = PanelContainer.new()
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_theme_stylebox_override(
		"panel",
		GameConfig.make_panel_style(GameConfig.COLOR_BG_PANEL, GameConfig.COLOR_BORDER_SUBTLE, 20, 2, 22, 10)
	)
	bottom_center.add_child(_status_panel)

	_status_label = Label.new()
	_status_label.text = "Ready"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.add_theme_font_override("font", GameConfig.get_bold_font())
	_status_label.add_theme_font_size_override("font_size", 17 if not touch else 22)
	_status_label.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
	_status_panel.add_child(_status_label)


func configure_players(
	player_count: int,
	is_ai_list: Array[bool],
	custom_labels: Array[String] = [],
	room_code: String = ""
) -> void:
	_player_count = player_count
	_room_code = room_code
	if _room_btn != null:
		_room_btn.visible = not room_code.is_empty()
		_room_btn.text = "Room: %s" % room_code
	if _menu_btn != null:
		_menu_btn.text = "Leave" if not room_code.is_empty() else "Menu"
	for i in range(4):
		_player_cards[i].visible = i < player_count
		if i < player_count:
			if i < custom_labels.size() and not custom_labels[i].is_empty():
				_player_type_labels[i].text = custom_labels[i]
			else:
				_player_type_labels[i].text = "AI" if is_ai_list[i] else "Human"
			_player_score_labels[i].text = "0"


func update_player_labels(custom_labels: Array[String]) -> void:
	for i in range(min(_player_count, custom_labels.size())):
		if not custom_labels[i].is_empty():
			_player_type_labels[i].text = custom_labels[i]


func update_state(
	scores: Array[int],
	current_player: int,
	is_ai_turn: bool,
	is_online: bool = false,
	local_slot: int = -1,
	active_label: String = ""
) -> void:
	for i in range(_player_count):
		_player_score_labels[i].text = str(scores[i])
		var active: bool = i == current_player
		var p_color: Color = GameConfig.PLAYER_COLORS[i]
		_player_turn_dots[i].visible = active
		if active:
			var active_bg: Color = Color(
				lerpf(GameConfig.COLOR_BG_CARD.r, p_color.r, 0.18),
				lerpf(GameConfig.COLOR_BG_CARD.g, p_color.g, 0.18),
				lerpf(GameConfig.COLOR_BG_CARD.b, p_color.b, 0.18),
				0.96
			)
			var sb: StyleBoxFlat = GameConfig.make_panel_style(active_bg, p_color, 12, 3, 12, 8)
			sb.shadow_color = Color(p_color.r, p_color.g, p_color.b, 0.42)
			sb.shadow_size = 14
			sb.shadow_offset = Vector2.ZERO
			_player_cards[i].add_theme_stylebox_override("panel", sb)
		else:
			_player_cards[i].add_theme_stylebox_override(
				"panel",
				GameConfig.make_panel_style(GameConfig.COLOR_BG_CARD, GameConfig.COLOR_BORDER_SUBTLE, 12, 1, 12, 8)
			)

	var active_color: Color = GameConfig.PLAYER_COLORS[current_player]
	var verb: String = "Tap" if GameConfig.is_touch_device() else "Click"
	if is_ai_turn:
		_status_label.text = "%s (AI) is thinking..." % GameConfig.PLAYER_TAGS[current_player]
	elif is_online:
		if current_player == local_slot:
			_status_label.text = "Your Turn (%s) — %s an edge to claim it" % [GameConfig.PLAYER_TAGS[current_player], verb]
		else:
			var who: String = active_label if not active_label.is_empty() else GameConfig.PLAYER_TAGS[current_player]
			_status_label.text = "Waiting for %s (%s)..." % [GameConfig.PLAYER_TAGS[current_player], who]
	else:
		_status_label.text = "%s's Turn — %s an edge to claim it" % [GameConfig.PLAYER_TAGS[current_player], verb]
	_status_panel.add_theme_stylebox_override(
		"panel",
		GameConfig.make_panel_style(GameConfig.COLOR_BG_PANEL, active_color, 20, 2, 22, 10)
	)


func show_bonus_banner(player_idx: int, boxes_gained: int) -> void:
	var p_color: Color = GameConfig.PLAYER_COLORS[player_idx]
	var tag: String = GameConfig.PLAYER_TAGS[player_idx]
	_bonus_label.text = "+%d  %s EXTRA TURN!" % [boxes_gained, tag]
	_bonus_label.add_theme_color_override("font_color", p_color.lightened(0.15))
	if _bonus_tween != null and _bonus_tween.is_running():
		_bonus_tween.kill()
	_bonus_label.modulate = Color(1, 1, 1, 1)
	_bonus_tween = create_tween()
	_bonus_tween.tween_interval(0.75)
	_bonus_tween.tween_property(_bonus_label, "modulate:a", 0.0, 0.35)


func set_muted_display(muted: bool) -> void:
	if _mute_btn != null:
		_mute_btn.text = "Sound: OFF" if muted else "Sound: ON"


func set_match_over() -> void:
	if _status_label != null:
		_status_label.text = "Match Complete!"
	if _status_panel != null:
		_status_panel.add_theme_stylebox_override(
			"panel",
			GameConfig.make_panel_style(GameConfig.COLOR_BG_PANEL, GameConfig.COLOR_BORDER_SUBTLE, 20, 2, 22, 10)
		)
