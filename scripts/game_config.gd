class_name GameConfig
extends RefCounted

const PLAYER_COLORS: Array[Color] = [
	Color(0.0, 0.898, 1.0, 1.0),    # P1: Cyan (#00E5FF)
	Color(1.0, 0.322, 0.322, 1.0),  # P2: Coral Red (#FF5252)
	Color(1.0, 0.702, 0.0, 1.0),    # P3: Amber Gold (#FFB300)
	Color(0.702, 0.4, 1.0, 1.0),    # P4: Violet (#B366FF)
]

const PLAYER_COLOR_NAMES: Array[String] = [
	"Cyan",
	"Coral Red",
	"Amber Gold",
	"Violet",
]

const PLAYER_TAGS: Array[String] = ["P1", "P2", "P3", "P4"]

const BOARD_SIZES: Array[int] = [4, 5, 6]
const BOARD_SIZE_LABELS: Array[String] = [
	"Small (4×4)",
	"Medium (5×5)",
	"Large (6×6)",
]
const MIN_CUSTOM_DOTS: int = 3
const MAX_CUSTOM_DOTS: int = 10
const DEFAULT_CUSTOM_ROWS: int = 5
const DEFAULT_CUSTOM_COLS: int = 5

const COLOR_BG_PANEL := Color(0.075, 0.098, 0.145, 0.92)
const COLOR_BG_CARD := Color(0.11, 0.14, 0.205, 0.94)
const COLOR_BORDER_SUBTLE := Color(0.24, 0.30, 0.42, 0.85)
const COLOR_TEXT_PRIMARY := Color(0.95, 0.97, 1.0, 1.0)
const COLOR_TEXT_MUTED := Color(0.66, 0.73, 0.84, 1.0)
const COLOR_ACCENT_BTN := Color(0.06, 0.62, 0.78, 1.0)
const COLOR_ACCENT_BTN_HOVER := Color(0.10, 0.74, 0.90, 1.0)
const COLOR_ACCENT_BTN_PRESSED := Color(0.04, 0.48, 0.62, 1.0)

static func is_touch_device() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")


static func get_bold_font() -> Font:
	return load("res://assets/fonts/font_bold.tres") as Font


static func get_regular_font() -> Font:
	return load("res://assets/fonts/font_regular.tres") as Font


static func make_panel_style(
	bg_color: Color = COLOR_BG_PANEL,
	border_color: Color = COLOR_BORDER_SUBTLE,
	radius: int = 14,
	border_width: int = 2,
	pad_x: int = 20,
	pad_y: int = 16
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_button_style(
	bg_color: Color,
	border_color: Color,
	radius: int = 10,
	border_width: int = 2,
	pad_x: int = 16,
	pad_y: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func apply_button_theme(
	btn: Button,
	normal_bg: Color,
	hover_bg: Color,
	pressed_bg: Color,
	border_color: Color,
	font_size: int = 18,
	bold: bool = true
) -> void:
	btn.add_theme_font_override("font", get_bold_font() if bold else get_regular_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", make_button_style(normal_bg, border_color))
	btn.add_theme_stylebox_override("hover", make_button_style(hover_bg, border_color.lightened(0.25)))
	btn.add_theme_stylebox_override("pressed", make_button_style(pressed_bg, border_color.lightened(0.1)))
	btn.add_theme_stylebox_override("focus", make_button_style(hover_bg, border_color.lightened(0.3)))


static func get_medal_info(rank: int, score: int, total_boxes: int, is_tied_first: bool) -> Dictionary:
	var dominance: float = 0.0
	if total_boxes > 0:
		dominance = float(score) / float(total_boxes)
	if rank == 1 and not is_tied_first:
		if dominance >= 0.60:
			return {"title": "Gold Grandmaster", "symbol": "★", "color": Color(1.0, 0.84, 0.2)}
		return {"title": "Gold Champion", "symbol": "★", "color": Color(1.0, 0.82, 0.25)}
	elif rank == 1 and is_tied_first:
		return {"title": "Co-Champion", "symbol": "★", "color": Color(1.0, 0.84, 0.35)}
	elif rank == 2:
		return {"title": "Silver Strategist", "symbol": "◆", "color": Color(0.82, 0.87, 0.94)}
	elif rank == 3:
		return {"title": "Bronze Tactician", "symbol": "●", "color": Color(0.86, 0.56, 0.34)}
	else:
		return {"title": "Contender", "symbol": "○", "color": Color(0.58, 0.65, 0.76)}
