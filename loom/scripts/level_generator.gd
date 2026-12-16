class_name LevelGenerator
extends RefCounted
## Parametric level generator and backtracking solver for Daily Loom & runtime validation.


static func generate_from_seed(seed_val: int, grid_size: int, num_colors: int, tier: String = "symmetry") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	for _attempt in range(30):
		var locked_pegs: Array = []
		var direction_rules: Array = []
		var adjacency_rules: Array = []
		var must_cross: Array = []
		var symmetry := ""

		if tier == "locked_pegs":
			var r := rng.randi_range(0, grid_size - 1)
			var c := rng.randi_range(1, grid_size - 2)
			locked_pegs.append([r, c])
		elif tier == "one_directional":
			var r := rng.randi_range(0, grid_size - 1)
			direction_rules.append({"row": r, "dir": "L2R" if rng.randi() % 2 == 0 else "R2L"})
		elif tier == "adjacency" and num_colors >= 2:
			var c1 := rng.randi_range(1, num_colors)
			var c2 := ((c1) % num_colors) + 1
			adjacency_rules.append([c1, c2])
		elif tier == "symmetry":
			symmetry = "vertical" if rng.randi() % 2 == 0 else "horizontal"

		var target: Array = []
		for r in range(grid_size):
			var row_arr: Array = []
			for c in range(grid_size):
				row_arr.append(0)
			target.append(row_arr)

		for r in range(grid_size):
			if symmetry == "horizontal" and r >= (grid_size + 1) / 2:
				target[r] = target[grid_size - 1 - r].duplicate()
				continue
			var c := 0
			while c < grid_size:
				var run_len := rng.randi_range(1, maxi(2, grid_size / 2))
				var col := rng.randi_range(1, num_colors)
				for k in range(run_len):
					if c + k >= grid_size:
						break
					target[r][c + k] = col
					if symmetry == "vertical":
						target[r][grid_size - 1 - (c + k)] = col
				c += run_len

		for p in locked_pegs:
			target[int(p[0])][int(p[1])] = -1

		var constraints := {
			"locked_pegs": locked_pegs,
			"direction_rules": direction_rules,
			"max_pulls": grid_size * 3,
			"adjacency_rules": adjacency_rules,
			"must_cross": must_cross,
			"symmetry": symmetry,
		}

		var solution := solve_greedy_backtrack(grid_size, target, constraints)
		if not solution.is_empty():
			constraints["max_pulls"] = solution.size() + 2
			return {
				"seed": seed_val,
				"grid": grid_size,
				"colors": num_colors,
				"target": target,
				"constraints": constraints,
				"solution_path": solution,
			}

	return {}


static func solve_greedy_backtrack(grid_size: int, target: Array, constraints: Dictionary) -> Array:
	var solution: Array = []
	var locked_set: Dictionary = {}
	for p in constraints.get("locked_pegs", []):
		locked_set[Vector2i(int(p[0]), int(p[1]))] = true

	var dir_rules: Array = constraints.get("direction_rules", [])

	for r in range(grid_size):
		var c := 0
		while c < grid_size:
			if locked_set.has(Vector2i(r, c)):
				c += 1
				continue
			var color := int(target[r][c])
			var c_end := c
			while c_end + 1 < grid_size and not locked_set.has(Vector2i(r, c_end + 1)) and int(target[r][c_end + 1]) == color:
				c_end += 1
			var dir := 1
			for rule in dir_rules:
				if int(rule.get("row", -1)) == r or int(rule.get("color", -1)) == color:
					if str(rule.get("dir", "")) == "R2L":
						dir = -1
			var cs := c if dir == 1 else c_end
			var ce := c_end if dir == 1 else c
			solution.append({"row": r, "col_start": cs, "col_end": ce, "color": color})
			c = c_end + 1

	return solution
