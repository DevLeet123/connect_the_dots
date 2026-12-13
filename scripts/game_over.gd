extends CanvasLayer

signal play_again_requested
signal change_setup_requested

var _title_label: Label
var _subtitle_label: Label
var _rankings_vbox: VBoxContainer
var _play_again_btn: Button
var _setup_btn: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	var touch: bool = GameConfig.is_touch_device()

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.06, 0.10, 0.68)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.add_theme_stylebox_override(
		"panel",
		GameConfig.make_panel_style(GameConfig.COLOR_BG_PANEL, Color(0.32, 0.42, 0.58, 0.92), 18, 2, 28, 24)
	)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "MATCH COMPLETE"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_override("font", GameConfig.get_bold_font())
	_title_label.add_theme_font_size_override("font_size", 36 if not touch else 40)
	_title_label.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = "Final Standings"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_override("font", GameConfig.get_regular_font())
	_subtitle_label.add_theme_font_size_override("font_size", 16 if not touch else 19)
	_subtitle_label.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_MUTED)
	vbox.add_child(_subtitle_label)

	_rankings_vbox = VBoxContainer.new()
	_rankings_vbox.add_theme_constant_override("separation", 8)
	vbox.add_child(_rankings_vbox)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer)

	var btn_hb := HBoxContainer.new()
	btn_hb.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_hb)

	var btn_h: float = 48.0 if not touch else 62.0
	var btn_font: int = 18 if not touch else 22

	_play_again_btn = Button.new()
	_play_again_btn.text = "Play Again"
	_play_again_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_again_btn.custom_minimum_size = Vector2(0, btn_h)
	_play_again_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_play_again_btn,
		GameConfig.COLOR_ACCENT_BTN,
		GameConfig.COLOR_ACCENT_BTN_HOVER,
		GameConfig.COLOR_ACCENT_BTN_PRESSED,
		Color(0.30, 0.90, 1.0),
		btn_font,
		true
	)
	_play_again_btn.pressed.connect(func() -> void: play_again_requested.emit())
	btn_hb.add_child(_play_again_btn)

	_setup_btn = Button.new()
	_setup_btn.text = "Change Setup"
	_setup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_setup_btn.custom_minimum_size = Vector2(0, btn_h)
	_setup_btn.focus_mode = Control.FOCUS_NONE
	GameConfig.apply_button_theme(
		_setup_btn,
		GameConfig.COLOR_BG_CARD,
		Color(0.18, 0.24, 0.35),
		Color(0.10, 0.14, 0.22),
		GameConfig.COLOR_BORDER_SUBTLE,
		btn_font,
		true
	)
	_setup_btn.pressed.connect(func() -> void: change_setup_requested.emit())
	btn_hb.add_child(_setup_btn)


func show_results(
	player_count: int,
	is_ai_list: Array[bool],
	scores: Array[int],
	total_boxes: int,
	is_online: bool = false,
	is_host: bool = true,
	custom_labels: Array[String] = []
) -> void:
	for child in _rankings_vbox.get_children():
		child.queue_free()

	if is_online:
		_setup_btn.text = "Leave Room"
		if is_host:
			_play_again_btn.text = "Rematch Room"
			_play_again_btn.disabled = false
		else:
			_play_again_btn.text = "Waiting for Host..."
			_play_again_btn.disabled = true
	else:
		_setup_btn.text = "Change Setup"
		_play_again_btn.text = "Play Again"
		_play_again_btn.disabled = false

	var entries: Array[Dictionary] = []
	for i in range(player_count):
		entries.append({
			"idx": i,
			"score": scores[i],
			"is_ai": is_ai_list[i],
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["score"])
		var sb: int = int(b["score"])
		if sa != sb:
			return sa > sb
		return int(a["idx"]) < int(b["idx"])
	)

	var top_score: int = int(entries[0]["score"])
	var winners: Array[int] = []
	for e in entries:
		if int(e["score"]) == top_score:
			winners.append(int(e["idx"]))

	var is_tie: bool = winners.size() > 1
	if is_tie:
		_title_label.text = "IT'S A TIE!"
		_title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		var names: PackedStringArray = []
		for w in winners:
			names.append(GameConfig.PLAYER_TAGS[w])
		_subtitle_label.text = "%s tied with %d squares each" % [" & ".join(names), top_score]
	else:
		var w_idx: int = winners[0]
		var w_color: Color = GameConfig.PLAYER_COLORS[w_idx]
		var w_type: String = custom_labels[w_idx] if w_idx < custom_labels.size() and not custom_labels[w_idx].is_empty() else ("AI" if is_ai_list[w_idx] else "Human")
		_title_label.text = "%s WINS!" % GameConfig.PLAYER_TAGS[w_idx]
		_title_label.add_theme_color_override("font_color", w_color.lightened(0.1))
		var pct: int = int(round((float(top_score) / float(max(1, total_boxes))) * 100.0))
		_subtitle_label.text = "%s (%s) captured %d of %d squares (%d%%)" % [
			GameConfig.PLAYER_COLOR_NAMES[w_idx],
			w_type,
			top_score,
			total_boxes,
			pct,
		]

	var touch: bool = GameConfig.is_touch_device()
	var current_rank: int = 1
	for i in range(entries.size()):
		if i > 0 and int(entries[i]["score"]) < int(entries[i - 1]["score"]):
			current_rank = i + 1
		var p_idx: int = int(entries[i]["idx"])
		var p_score: int = int(entries[i]["score"])
		var p_ai: bool = bool(entries[i]["is_ai"])
		var p_color: Color = GameConfig.PLAYER_COLORS[p_idx]
		var medal: Dictionary = GameConfig.get_medal_info(current_rank, p_score, total_boxes, is_tie)

		var row_panel := PanelContainer.new()
		var border_col: Color = p_color if current_rank == 1 else GameConfig.COLOR_BORDER_SUBTLE
		row_panel.add_theme_stylebox_override(
			"panel",
			GameConfig.make_panel_style(GameConfig.COLOR_BG_CARD, border_col, 10, 2 if current_rank == 1 else 1, 14, 10)
		)
		_rankings_vbox.add_child(row_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		row_panel.add_child(hb)

		var rank_lbl := Label.new()
		rank_lbl.text = "#%d" % current_rank
		rank_lbl.custom_minimum_size = Vector2(32, 0)
		rank_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		rank_lbl.add_theme_font_size_override("font_size", 18 if not touch else 22)
		rank_lbl.add_theme_color_override("font_color", medal["color"] as Color)
		hb.add_child(rank_lbl)

		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(40, 32)
		badge.add_theme_stylebox_override(
			"panel",
			GameConfig.make_button_style(p_color, p_color.lightened(0.2), 8, 1, 6, 4)
		)
		hb.add_child(badge)

		var tag_lbl := Label.new()
		tag_lbl.text = GameConfig.PLAYER_TAGS[p_idx]
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		tag_lbl.add_theme_font_size_override("font_size", 15)
		tag_lbl.add_theme_color_override("font_color", Color(0.05, 0.07, 0.12))
		badge.add_child(tag_lbl)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 0)
		hb.add_child(info_vb)

		var p_label: String = custom_labels[p_idx] if p_idx < custom_labels.size() and not custom_labels[p_idx].is_empty() else ("AI" if p_ai else "Human")
		var name_lbl := Label.new()
		name_lbl.text = "%s (%s)" % [GameConfig.PLAYER_COLOR_NAMES[p_idx], p_label]
		name_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		name_lbl.add_theme_font_size_override("font_size", 16 if not touch else 19)
		name_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
		info_vb.add_child(name_lbl)

		var medal_lbl := Label.new()
		medal_lbl.text = "%s %s" % [str(medal["symbol"]), str(medal["title"])]
		medal_lbl.add_theme_font_override("font", GameConfig.get_regular_font())
		medal_lbl.add_theme_font_size_override("font_size", 13 if not touch else 16)
		medal_lbl.add_theme_color_override("font_color", medal["color"] as Color)
		info_vb.add_child(medal_lbl)

		var score_lbl := Label.new()
		var pct_p: int = int(round((float(p_score) / float(max(1, total_boxes))) * 100.0))
		score_lbl.text = "%d pts (%d%%)" % [p_score, pct_p]
		score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_lbl.add_theme_font_override("font", GameConfig.get_bold_font())
		score_lbl.add_theme_font_size_override("font_size", 18 if not touch else 22)
		score_lbl.add_theme_color_override("font_color", GameConfig.COLOR_TEXT_PRIMARY)
		hb.add_child(score_lbl)

	visible = true
