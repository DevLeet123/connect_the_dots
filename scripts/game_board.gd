extends Node3D

signal edge_clicked(is_horizontal: bool, row: int, col: int)
signal edge_hovered(is_horizontal: bool, row: int, col: int)

@export var max_board_width: float = 7.2
@export var max_board_depth: float = 4.6
@export var max_cell_spacing: float = 1.40
@export var rod_elevation: float = 0.105

var _rows_dots: int = 5
var _cols_dots: int = 5
var _board_width: float = 4.2
var _board_depth: float = 4.2
var _cell_spacing: float = 1.05
var _dot_radius: float = 0.145
var _rod_radius: float = 0.068

var _interactive: bool = false
var _active_player_color: Color = GameConfig.PLAYER_COLORS[0]

var _dynamic_root: Node3D
var _preview_rod: MeshInstance3D
var _preview_mat: StandardMaterial3D

var _edge_areas: Dictionary = {}  # key "h_r_c" or "v_r_c" -> Area3D
var _claimed_keys: Dictionary = {}
var _hovered_key: String = ""
var _pulse_time: float = 0.0


func _ready() -> void:
	_dynamic_root = Node3D.new()
	_dynamic_root.name = "BoardElements"
	add_child(_dynamic_root)

	_preview_mat = StandardMaterial3D.new()
	_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_mat.albedo_color = Color(0.0, 0.898, 1.0, 0.45)
	_preview_mat.emission_enabled = true
	_preview_mat.emission = GameConfig.PLAYER_COLORS[0]
	_preview_mat.emission_energy_multiplier = 0.75
	_preview_mat.roughness = 0.25
	_preview_mat.no_depth_test = false

	_preview_rod = MeshInstance3D.new()
	_preview_rod.name = "HoverPreviewRod"
	_preview_rod.visible = false
	_preview_rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_preview_rod)


func _process(delta: float) -> void:
	if _preview_rod != null and _preview_rod.visible:
		_pulse_time += delta * 4.5
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time)
		var c: Color = _active_player_color
		c.a = lerpf(0.36, 0.62, pulse)
		_preview_mat.albedo_color = c
		_preview_mat.emission_energy_multiplier = lerpf(0.55, 1.05, pulse)


func set_interactive(enabled: bool, player_color: Color) -> void:
	_interactive = enabled
	_active_player_color = player_color
	if _preview_mat != null:
		_preview_mat.emission = player_color
		var c: Color = player_color
		c.a = 0.48
		_preview_mat.albedo_color = c
	if not _interactive:
		_clear_hover()


func get_board_footprint() -> Vector2:
	return Vector2(_board_width, _board_depth)


func get_cell_spacing() -> float:
	return _cell_spacing


func build_board(rows_dots: int, cols_dots: int = -1) -> void:
	if cols_dots < 0:
		cols_dots = rows_dots
	_clear_hover()
	_edge_areas.clear()
	_claimed_keys.clear()
	for child in _dynamic_root.get_children():
		child.queue_free()

	_rows_dots = clampi(rows_dots, GameConfig.MIN_CUSTOM_DOTS, GameConfig.MAX_CUSTOM_DOTS)
	_cols_dots = clampi(cols_dots, GameConfig.MIN_CUSTOM_DOTS, GameConfig.MAX_CUSTOM_DOTS)
	var box_rows: int = _rows_dots - 1
	var box_cols: int = _cols_dots - 1

	_cell_spacing = minf(
		minf(max_board_width / float(box_cols), max_board_depth / float(box_rows)),
		max_cell_spacing
	)
	_board_width = _cell_spacing * float(box_cols)
	_board_depth = _cell_spacing * float(box_rows)
	_dot_radius = clampf(_cell_spacing * 0.145, 0.014, 0.175)
	_rod_radius = clampf(_cell_spacing * 0.068, 0.007, 0.082)
	rod_elevation = _dot_radius * 0.72

	# Update preview cylinder mesh dimensions
	var preview_mesh := CylinderMesh.new()
	preview_mesh.top_radius = _rod_radius * 0.95
	preview_mesh.bottom_radius = _rod_radius * 0.95
	preview_mesh.height = _cell_spacing - _dot_radius * 0.6
	preview_mesh.radial_segments = 16
	_preview_rod.mesh = preview_mesh
	_preview_rod.material_override = _preview_mat

	_build_guide_grooves(box_rows, box_cols)
	_build_dots()
	_build_edge_hitboxes(box_rows, box_cols)


func _dot_world_pos(row: int, col: int) -> Vector3:
	var half_w: float = _board_width * 0.5
	var half_d: float = _board_depth * 0.5
	var x: float = -half_w + float(col) * _cell_spacing
	var z: float = -half_d + float(row) * _cell_spacing
	return Vector3(x, 0.0, z)


func _edge_key(is_h: bool, row: int, col: int) -> String:
	return ("%s_%d_%d" % ["h" if is_h else "v", row, col])


func _edge_center(is_h: bool, row: int, col: int) -> Vector3:
	var p1: Vector3 = _dot_world_pos(row, col)
	var p2: Vector3 = _dot_world_pos(row, col + 1) if is_h else _dot_world_pos(row + 1, col)
	var mid: Vector3 = (p1 + p2) * 0.5
	mid.y = rod_elevation
	return mid


func _build_guide_grooves(box_rows: int, box_cols: int) -> void:
	var groove_mat := StandardMaterial3D.new()
	groove_mat.albedo_color = Color(0.18, 0.22, 0.31, 1.0)
	groove_mat.roughness = 0.75
	groove_mat.metallic = 0.2

	var groove_thick: float = clampf(_cell_spacing * 0.032, 0.004, 0.034)
	var h_mesh := BoxMesh.new()
	h_mesh.size = Vector3(maxf(0.005, _cell_spacing - _dot_radius * 1.4), 0.012, groove_thick)
	var v_mesh := BoxMesh.new()
	v_mesh.size = Vector3(groove_thick, 0.012, maxf(0.005, _cell_spacing - _dot_radius * 1.4))

	var h_mm := MultiMesh.new()
	h_mm.transform_format = MultiMesh.TRANSFORM_3D
	h_mm.mesh = h_mesh
	h_mm.instance_count = _rows_dots * box_cols
	var idx: int = 0
	for r in range(_rows_dots):
		for c in range(box_cols):
			var pos: Vector3 = _edge_center(true, r, c)
			pos.y = 0.008
			h_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, pos))
			idx += 1
	var h_mmi := MultiMeshInstance3D.new()
	h_mmi.multimesh = h_mm
	h_mmi.material_override = groove_mat
	h_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dynamic_root.add_child(h_mmi)

	var v_mm := MultiMesh.new()
	v_mm.transform_format = MultiMesh.TRANSFORM_3D
	v_mm.mesh = v_mesh
	v_mm.instance_count = box_rows * _cols_dots
	idx = 0
	for r in range(box_rows):
		for c in range(_cols_dots):
			var pos: Vector3 = _edge_center(false, r, c)
			pos.y = 0.008
			v_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, pos))
			idx += 1
	var v_mmi := MultiMeshInstance3D.new()
	v_mmi.multimesh = v_mm
	v_mmi.material_override = groove_mat
	v_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dynamic_root.add_child(v_mmi)


func _build_dots() -> void:
	var total_dots: int = _rows_dots * _cols_dots
	var high_density: bool = total_dots > 225

	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = _dot_radius
	sphere_mesh.height = _dot_radius * 2.0
	sphere_mesh.radial_segments = 10 if high_density else 24
	sphere_mesh.rings = 6 if high_density else 14

	var dot_mat := StandardMaterial3D.new()
	dot_mat.albedo_color = Color(0.86, 0.90, 0.96, 1.0)
	dot_mat.metallic = 0.88
	dot_mat.roughness = 0.16

	var socket_mesh := CylinderMesh.new()
	socket_mesh.top_radius = _dot_radius * 1.24
	socket_mesh.bottom_radius = _dot_radius * 1.34
	socket_mesh.height = minf(0.036, _dot_radius * 0.5)
	socket_mesh.radial_segments = 10 if high_density else 20

	var socket_mat := StandardMaterial3D.new()
	socket_mat.albedo_color = Color(0.11, 0.14, 0.20, 1.0)
	socket_mat.metallic = 0.65
	socket_mat.roughness = 0.35

	var dot_mm := MultiMesh.new()
	dot_mm.transform_format = MultiMesh.TRANSFORM_3D
	dot_mm.mesh = sphere_mesh
	dot_mm.instance_count = total_dots

	var sock_mm := MultiMesh.new()
	sock_mm.transform_format = MultiMesh.TRANSFORM_3D
	sock_mm.mesh = socket_mesh
	sock_mm.instance_count = total_dots

	var idx: int = 0
	for r in range(_rows_dots):
		for c in range(_cols_dots):
			var base: Vector3 = _dot_world_pos(r, c)
			sock_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(base.x, socket_mesh.height * 0.5, base.z)))
			dot_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(base.x, _dot_radius * 0.78, base.z)))
			idx += 1

	var sock_mmi := MultiMeshInstance3D.new()
	sock_mmi.multimesh = sock_mm
	sock_mmi.material_override = socket_mat
	sock_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dynamic_root.add_child(sock_mmi)

	var dot_mmi := MultiMeshInstance3D.new()
	dot_mmi.multimesh = dot_mm
	dot_mmi.material_override = dot_mat
	dot_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if high_density else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_dynamic_root.add_child(dot_mmi)
    
func _build_edge_hitboxes(box_rows: int, box_cols: int) -> void:
	var hit_len: float = _cell_spacing * 0.80
	var hit_thick: float = _cell_spacing * 0.44
	var hit_height: float = clampf(_cell_spacing * 0.30, 0.04, 0.32)

	var h_shape := BoxShape3D.new()
	h_shape.size = Vector3(hit_len, hit_height, hit_thick)

	var v_shape := BoxShape3D.new()
	v_shape.size = Vector3(hit_thick, hit_height, hit_len)

	for r in range(_rows_dots):
		for c in range(box_cols):
			_create_edge_area(true, r, c, h_shape)

	for r in range(box_rows):
		for c in range(_cols_dots):
			_create_edge_area(false, r, c, v_shape)


func _create_edge_area(is_h: bool, row: int, col: int, shape: BoxShape3D) -> void:
	var area := Area3D.new()
	area.collision_layer = 2
	area.collision_mask = 0
	area.input_ray_pickable = true
	area.position = _edge_center(is_h, row, col)
	area.set_meta("is_h", is_h)
	area.set_meta("row", row)
	area.set_meta("col", col)

	var col_node := CollisionShape3D.new()
	col_node.shape = shape
	area.add_child(col_node)
	_dynamic_root.add_child(area)

	var key: String = _edge_key(is_h, row, col)
	_edge_areas[key] = area


func place_rod(is_h: bool, row: int, col: int, player_idx: int) -> void:
	var key: String = _edge_key(is_h, row, col)
	if _claimed_keys.has(key):
		return
	_claimed_keys[key] = true

	if _hovered_key == key:
		_clear_hover()

	if _edge_areas.has(key):
		var area: Area3D = _edge_areas[key] as Area3D
		if area != null:
			area.collision_layer = 0
			area.input_ray_pickable = false

	var color: Color = GameConfig.PLAYER_COLORS[player_idx]
	var rod_mesh := CylinderMesh.new()
	rod_mesh.top_radius = _rod_radius
	rod_mesh.bottom_radius = _rod_radius
	rod_mesh.height = _cell_spacing - _dot_radius * 0.45
	rod_mesh.radial_segments = 18

	var rod_mat := StandardMaterial3D.new()
	rod_mat.albedo_color = color
	rod_mat.roughness = 0.22
	rod_mat.metallic = 0.22
	rod_mat.emission_enabled = true
	rod_mat.emission = color
	rod_mat.emission_energy_multiplier = 0.62

	var rod := MeshInstance3D.new()
	rod.mesh = rod_mesh
	rod.material_override = rod_mat
	rod.position = _edge_center(is_h, row, col)
	if is_h:
		rod.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	else:
		rod.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	rod.scale = Vector3(0.25, 0.05, 0.25)
	_dynamic_root.add_child(rod)

	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(rod, "scale", Vector3.ONE, 0.18)


func place_box_tile(box_col: int, box_row: int, player_idx: int) -> void:
	var top_left: Vector3 = _dot_world_pos(box_row, box_col)
	var bot_right: Vector3 = _dot_world_pos(box_row + 1, box_col + 1)
	var center: Vector3 = (top_left + bot_right) * 0.5

	var color: Color = GameConfig.PLAYER_COLORS[player_idx]
	var tile_w: float = _cell_spacing * 0.78
	var tile_h: float = clampf(_cell_spacing * 0.125, 0.014, 0.145)
	var cap_h: float = clampf(_cell_spacing * 0.022, 0.004, 0.026)

	var pivot := Node3D.new()
	pivot.position = Vector3(center.x, 0.008, center.z)
	pivot.scale = Vector3(0.84, 0.02, 0.84)
	_dynamic_root.add_child(pivot)

	# Main extruded tile body
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(tile_w, tile_h, tile_w)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = color.darkened(0.10)
	body_mat.roughness = 0.30
	body_mat.metallic = 0.18
	body_mat.emission_enabled = true
	body_mat.emission = color
	body_mat.emission_energy_multiplier = 0.28

	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = body_mat
	body.position = Vector3(0.0, tile_h * 0.5, 0.0)
	pivot.add_child(body)

	# Beveled top cap
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(tile_w * 0.88, cap_h, tile_w * 0.88)
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = color.lightened(0.06)
	cap_mat.roughness = 0.22
	cap_mat.metallic = 0.12
	cap_mat.emission_enabled = true
	cap_mat.emission = color
	cap_mat.emission_energy_multiplier = 0.36

	var cap := MeshInstance3D.new()
	cap.mesh = cap_mesh
	cap.material_override = cap_mat
	cap.position = Vector3(0.0, tile_h + cap_h * 0.5, 0.0)
	pivot.add_child(cap)

	# Stamped player number (P1, P2, P3, P4)
	var lbl := Label3D.new()
	lbl.text = GameConfig.PLAYER_TAGS[player_idx]
	lbl.font = GameConfig.get_bold_font()
	lbl.font_size = 76
	lbl.pixel_size = clampf(_cell_spacing * 0.0044, 0.00045, 0.0056)
	lbl.modulate = Color(1.0, 1.0, 1.0, 0.98)
	lbl.outline_modulate = Color(0.04, 0.06, 0.11, 0.92)
	lbl.outline_size = 16
	lbl.shaded = false
	lbl.no_depth_test = false
	lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lbl.position = Vector3(0.0, tile_h + cap_h + 0.008, 0.0)
	pivot.add_child(lbl)

	var tw: Tween = create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(pivot, "scale", Vector3.ONE, 0.28)


func _unhandled_input(event: InputEvent) -> void:
	if not _interactive:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_update_hover_at(mm.position)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var hit: Dictionary = _raycast_edge(mb.position)
			if not hit.is_empty():
				var is_h: bool = bool(hit["is_h"])
				var row: int = int(hit["row"])
				var col: int = int(hit["col"])
				var key: String = _edge_key(is_h, row, col)
				if not _claimed_keys.has(key):
					edge_clicked.emit(is_h, row, col)
					get_viewport().set_input_as_handled()


func _update_hover_at(screen_pos: Vector2) -> void:
	var hit: Dictionary = _raycast_edge(screen_pos)
	if hit.is_empty():
		_clear_hover()
		return
	var is_h: bool = bool(hit["is_h"])
	var row: int = int(hit["row"])
	var col: int = int(hit["col"])
	var key: String = _edge_key(is_h, row, col)
	if _claimed_keys.has(key):
		_clear_hover()
		return

	if _hovered_key != key:
		_hovered_key = key
		_preview_rod.position = _edge_center(is_h, row, col)
		if is_h:
			_preview_rod.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		else:
			_preview_rod.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_preview_rod.visible = true
		edge_hovered.emit(is_h, row, col)


func _clear_hover() -> void:
	_hovered_key = ""
	if _preview_rod != null:
		_preview_rod.visible = false


func _raycast_edge(screen_pos: Vector2) -> Dictionary:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 40.0, 2)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var res: Dictionary = space.intersect_ray(query)
	if res.is_empty():
		return {}
	var collider: Object = res.get("collider", null)
	if collider is Area3D:
		var area: Area3D = collider as Area3D
		if area.has_meta("is_h"):
			return {
				"is_h": bool(area.get_meta("is_h")),
				"row": int(area.get_meta("row")),
				"col": int(area.get_meta("col")),
			}
	return {}


func get_edge_screen_position(is_h: bool, row: int, col: int) -> Vector2:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return Vector2.ZERO
	return cam.unproject_position(to_global(_edge_center(is_h, row, col)))
