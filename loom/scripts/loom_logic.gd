class_name LoomLogic
extends RefCounted
## Pure grid state, constraint validation, thread placement, and fray undo logic.

var grid_size: int = 3
var num_colors: int = 2
var board: Array = []
var target: Array = []
var constraints: Dictionary = {}
var max_pulls: int = 10
var pulls_history: Array = [] # Each entry: {pull: Dict, prev_row: Array}

var _locked_lookup: Dictionary = {} # Vector2i -> true


func init_from_level(data: Dictionary) -> void:
	grid_size = int(data.get("grid", 3))
	num_colors = int(data.get("colors", 2))
	target = _deep_copy_grid(data.get("target", []))
	constraints = data.get("constraints", {})
	max_pulls = int(constraints.get("max_pulls", grid_size * 3))
	pulls_history.clear()
	_locked_lookup.clear()

	for p in constraints.get("locked_pegs", []):
		if typeof(p) == TYPE_ARRAY and p.size() >= 2:
			_locked_lookup[Vector2i(int(p[0]), int(p[1]))] = true

	board.clear()
	for r in range(grid_size):
		var row_arr: Array = []
		for c in range(grid_size):
			if _locked_lookup.has(Vector2i(r, c)):
				row_arr.append(-1)
			else:
				row_arr.append(0)
		board.append(row_arr)


func is_peg_locked(r: int, c: int) -> bool:
	return _locked_lookup.has(Vector2i(r, c))


func get_remaining_pulls() -> int:
	return maxi(0, max_pulls - pulls_history.size())


func get_fill_ratio() -> float:
	if target.is_empty():
		return 0.0
	var total := 0
	var placed := 0
	for r in range(grid_size):
		for c in range(grid_size):
			if _locked_lookup.has(Vector2i(r, c)):
				continue
			total += 1
			if int(board[r][c]) > 0:
				placed += 1
	if total == 0:
		return 0.0
	return float(placed) / float(total)


func can_pull(row: int, col_start: int, col_end: int, color: int) -> Dictionary:
	if row < 0 or row >= grid_size or col_start < 0 or col_start >= grid_size or col_end < 0 or col_end >= grid_size:
		return {"ok": false, "reason": "out_of_bounds"}
	if pulls_history.size() >= max_pulls:
		return {"ok": false, "reason": "no_pulls_left"}
	if color < 1 or color > num_colors:
		return {"ok": false, "reason": "invalid_color"}

	var c1 := mini(col_start, col_end)
	var c2 := maxi(col_start, col_end)
	for c in range(c1, c2 + 1):
		if is_peg_locked(row, c):
			return {"ok": false, "reason": "locked_peg"}

	var dir := 1 if col_start <= col_end else -1
	for rule in constraints.get("direction_rules", []):
		var rule_row = rule.get("row", -1)
		var rule_color = rule.get("color", -1)
		var req_dir := str(rule.get("dir", ""))
		if int(rule_row) == row or int(rule_color) == color:
			if req_dir == "L2R" and dir != 1:
				return {"ok": false, "reason": "wrong_direction"}
			if req_dir == "R2L" and dir != -1:
				return {"ok": false, "reason": "wrong_direction"}

	return {"ok": true, "reason": ""}


func apply_pull(row: int, col_start: int, col_end: int, color: int) -> bool:
	var check := can_pull(row, col_start, col_end, color)
	if not check["ok"]:
		return false

	var prev_row: Array = board[row].duplicate()
	var c1 := mini(col_start, col_end)
	var c2 := maxi(col_start, col_end)
	for c in range(c1, c2 + 1):
		board[row][c] = color

	pulls_history.append({
		"pull": {"row": row, "col_start": col_start, "col_end": col_end, "color": color},
		"prev_row": prev_row,
	})
	return true


func undo_fray() -> Dictionary:
	if pulls_history.is_empty():
		return {}
	var last: Dictionary = pulls_history.pop_back()
	var pull: Dictionary = last["pull"]
	var r := int(pull["row"])
	board[r] = last["prev_row"].duplicate()
	return pull


func check_constraints_satisfied() -> bool:
	# 1. Must cross
	var must_cross: Array = constraints.get("must_cross", [])
	if not must_cross.is_empty():
		var crossed: Dictionary = {}
		for entry in pulls_history:
			var p: Dictionary = entry["pull"]
			var pr := int(p["row"])
			var c1 := mini(int(p["col_start"]), int(p["col_end"]))
			var c2 := maxi(int(p["col_start"]), int(p["col_end"]))
			for c in range(c1, c2 + 1):
				crossed[Vector2i(pr, c)] = true
		for pt in must_cross:
			if not crossed.has(Vector2i(int(pt[0]), int(pt[1]))):
				return false

	# 2. Adjacency rules
	var adj: Array = constraints.get("adjacency_rules", [])
	if not adj.is_empty():
		var forbidden: Dictionary = {}
		for pair in adj:
			var a := mini(int(pair[0]), int(pair[1]))
			var b := maxi(int(pair[0]), int(pair[1]))
			forbidden[Vector2i(a, b)] = true
		for r in range(grid_size):
			for c in range(grid_size):
				var v := int(board[r][c])
				if v <= 0:
					continue
				if r + 1 < grid_size and int(board[r + 1][c]) > 0:
					var nb := int(board[r + 1][c])
					if forbidden.has(Vector2i(mini(v, nb), maxi(v, nb))):
						return false
				if c + 1 < grid_size and int(board[r][c + 1]) > 0:
					var nb2 := int(board[r][c + 1])
					if forbidden.has(Vector2i(mini(v, nb2), maxi(v, nb2))):
						return false

	return true


func _deep_copy_grid(src: Array) -> Array:
	var out: Array = []
	for r in src:
		if typeof(r) == TYPE_ARRAY:
			out.append(r.duplicate())
	return out
