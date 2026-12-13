class_name BoardLogic
extends RefCounted

var rows_dots: int = 5
var cols_dots: int = 5
var box_rows: int = 4
var box_cols: int = 4
var total_boxes: int = 16
var h_edges: Array = []
var v_edges: Array = []
var boxes: Array = []
var total_edges: int = 0
var claimed_edges: int = 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()
	reset(5, 5)


func reset(r_dots: int, c_dots: int = -1) -> void:
	if c_dots < 0:
		c_dots = r_dots
	rows_dots = clampi(r_dots, GameConfig.MIN_CUSTOM_DOTS, GameConfig.MAX_CUSTOM_DOTS)
	cols_dots = clampi(c_dots, GameConfig.MIN_CUSTOM_DOTS, GameConfig.MAX_CUSTOM_DOTS)
	box_rows = rows_dots - 1
	box_cols = cols_dots - 1
	total_boxes = box_rows * box_cols
	total_edges = rows_dots * box_cols + box_rows * cols_dots
	claimed_edges = 0

	h_edges = []
	for r in range(rows_dots):
		var row: Array[int] = []
		row.resize(box_cols)
		row.fill(-1)
		h_edges.append(row)

	v_edges = []
	for r in range(box_rows):
		var row: Array[int] = []
		row.resize(cols_dots)
		row.fill(-1)
		v_edges.append(row)

	boxes = []
	for r in range(box_rows):
		var row: Array[int] = []
		row.resize(box_cols)
		row.fill(-1)
		boxes.append(row)


func is_edge_claimed(is_horizontal: bool, row: int, col: int) -> bool:
	if is_horizontal:
		var r_arr: Array = h_edges[row]
		return int(r_arr[col]) != -1
	else:
		var r_arr: Array = v_edges[row]
		return int(r_arr[col]) != -1


func get_box_edge_count(br: int, bc: int) -> int:
	return _box_edge_count_on(h_edges, v_edges, br, bc)


func _box_edge_count_on(h_arr: Array, v_arr: Array, br: int, bc: int) -> int:
	var count: int = 0
	var top_row: Array = h_arr[br]
	var bot_row: Array = h_arr[br + 1]
	var side_row: Array = v_arr[br]
	if int(top_row[bc]) != -1:
		count += 1
	if int(bot_row[bc]) != -1:
		count += 1
	if int(side_row[bc]) != -1:
		count += 1
	if int(side_row[bc + 1]) != -1:
		count += 1
	return count


func get_adjacent_boxes(is_horizontal: bool, row: int, col: int) -> Array[Vector2i]:
	var adj: Array[Vector2i] = []
	if is_horizontal:
		if row > 0:
			adj.append(Vector2i(col, row - 1))
		if row < box_rows:
			adj.append(Vector2i(col, row))
	else:
		if col > 0:
			adj.append(Vector2i(col - 1, row))
		if col < box_cols:
			adj.append(Vector2i(col, row))
	return adj


func claim_edge(is_horizontal: bool, row: int, col: int, player_idx: int) -> Array[Vector2i]:
	if is_edge_claimed(is_horizontal, row, col):
		return []

	if is_horizontal:
		var r_arr: Array = h_edges[row]
		r_arr[col] = player_idx
	else:
		var r_arr: Array = v_edges[row]
		r_arr[col] = player_idx
	claimed_edges += 1

	var completed: Array[Vector2i] = []
	var adj: Array[Vector2i] = get_adjacent_boxes(is_horizontal, row, col)
	for b in adj:
		if get_box_edge_count(b.y, b.x) == 4:
			var b_row: Array = boxes[b.y]
			if int(b_row[b.x]) == -1:
				b_row[b.x] = player_idx
				completed.append(b)
	return completed


func is_game_over() -> bool:
	return claimed_edges >= total_edges


func get_unclaimed_edges() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for r in range(rows_dots):
		var row_arr: Array = h_edges[r]
		for c in range(box_cols):
			if int(row_arr[c]) == -1:
				list.append({"h": true, "r": r, "c": c})
	for r in range(box_rows):
		var row_arr: Array = v_edges[r]
		for c in range(cols_dots):
			if int(row_arr[c]) == -1:
				list.append({"h": false, "r": r, "c": c})
	return list


func choose_ai_move() -> Dictionary:
	var unclaimed: Array[Dictionary] = get_unclaimed_edges()
	if unclaimed.is_empty():
		return {}

	# Priority 1: Take any edge that completes a 3-sided square (prefer double completions)
	var double_score_moves: Array[Dictionary] = []
	var single_score_moves: Array[Dictionary] = []
	for edge in unclaimed:
		var is_h: bool = bool(edge["h"])
		var r: int = int(edge["r"])
		var c: int = int(edge["c"])
		var adj: Array[Vector2i] = get_adjacent_boxes(is_h, r, c)
		var completed_now: int = 0
		for b in adj:
			if get_box_edge_count(b.y, b.x) == 3:
				completed_now += 1
		if completed_now >= 2:
			double_score_moves.append(edge)
		elif completed_now == 1:
			single_score_moves.append(edge)

	if not double_score_moves.is_empty():
		return double_score_moves[rng.randi_range(0, double_score_moves.size() - 1)]
	if not single_score_moves.is_empty():
		return single_score_moves[rng.randi_range(0, single_score_moves.size() - 1)]

	# Priority 2: Pick a safe edge that does NOT give the next player a 3-sided square
	var safe_moves: Array[Dictionary] = []
	for edge in unclaimed:
		var is_h: bool = bool(edge["h"])
		var r: int = int(edge["r"])
		var c: int = int(edge["c"])
		var adj: Array[Vector2i] = get_adjacent_boxes(is_h, r, c)
		var is_safe: bool = true
		for b in adj:
			if get_box_edge_count(b.y, b.x) >= 2:
				is_safe = false
				break
		if is_safe:
			safe_moves.append(edge)

	if not safe_moves.is_empty():
		return safe_moves[rng.randi_range(0, safe_moves.size() - 1)]

# Priority 3: No safe edge exists — sample up to 60 edges on huge boards to stay instant
	var candidates: Array[Dictionary] = unclaimed
	if candidates.size() > 60:
		candidates = unclaimed.duplicate()
		candidates.shuffle()
		candidates.resize(60)
	var min_sacrifice: int = 999999
	var best_sacrifice_moves: Array[Dictionary] = []
	for edge in candidates:
		var sac: int = _simulate_chain_sacrifice(bool(edge["h"]), int(edge["r"]), int(edge["c"]))
		if sac < min_sacrifice:
			min_sacrifice = sac
			best_sacrifice_moves = [edge]
		elif sac == min_sacrifice:
			best_sacrifice_moves.append(edge)
            
func _simulate_chain_sacrifice(is_h: bool, row: int, col: int) -> int:
	# Deep-copy h_edges and v_edges
	var sim_h: Array = []
	for r in range(rows_dots):
		var src: Array = h_edges[r]
		sim_h.append(src.duplicate())
	var sim_v: Array = []
	for r in range(box_rows):
		var src: Array = v_edges[r]
		sim_v.append(src.duplicate())

	# Place the candidate move
	if is_h:
		var r_arr: Array = sim_h[row]
		r_arr[col] = 99
	else:
		var r_arr: Array = sim_v[row]
		r_arr[col] = 99

	# Greedily capture all 3-sided boxes the opponent can chain immediately via a work queue
	var queue: Array[Vector2i] = get_adjacent_boxes(is_h, row, col)
	var sacrificed: int = 0
	while not queue.is_empty():
		var b: Vector2i = queue.pop_back()
		var br: int = b.y
		var bc: int = b.x
		if _box_edge_count_on(sim_h, sim_v, br, bc) != 3:
			continue

		var top_row: Array = sim_h[br]
		var bot_row: Array = sim_h[br + 1]
		var side_row: Array = sim_v[br]
		var claimed_h: bool = true
		var claimed_r: int = br
		var claimed_c: int = bc
		if int(top_row[bc]) == -1:
			top_row[bc] = 99
			claimed_h = true
			claimed_r = br
			claimed_c = bc
		elif int(bot_row[bc]) == -1:
			bot_row[bc] = 99
			claimed_h = true
			claimed_r = br + 1
			claimed_c = bc
		elif int(side_row[bc]) == -1:
			side_row[bc] = 99
			claimed_h = false
			claimed_r = br
			claimed_c = bc
		elif int(side_row[bc + 1]) == -1:
			side_row[bc + 1] = 99
			claimed_h = false
			claimed_r = br
			claimed_c = bc + 1

		sacrificed += 1
		for next_b in get_adjacent_boxes(claimed_h, claimed_r, claimed_c):
			if _box_edge_count_on(sim_h, sim_v, next_b.y, next_b.x) == 3:
				queue.append(next_b)
	return sacrificed
