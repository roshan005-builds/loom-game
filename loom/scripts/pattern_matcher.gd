class_name PatternMatcher
extends RefCounted
## Real-time weave preview diff and final level-completion check.


static func count_matching_cells(board: Array, target: Array) -> int:
	var matches := 0
	for r in range(mini(board.size(), target.size())):
		var b_row: Array = board[r]
		var t_row: Array = target[r]
		for c in range(mini(b_row.size(), t_row.size())):
			if int(b_row[c]) == int(t_row[c]):
				matches += 1
	return matches


static func is_pattern_matched(logic: LoomLogic) -> bool:
	if logic.board.size() != logic.target.size():
		return false
	for r in range(logic.grid_size):
		for c in range(logic.grid_size):
			if int(logic.board[r][c]) != int(logic.target[r][c]):
				return false
	return logic.check_constraints_satisfied()
