"""Parametric level generator and backtracking solver for LOOM (levels 1-120).

Generates level_001.json through level_120.json in loom/data/levels/
and weavers_notes.json in loom/data/notes/.
"""

import json
import os
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEVELS_DIR = ROOT / "loom" / "data" / "levels"
NOTES_DIR = ROOT / "loom" / "data" / "notes"


def get_level_params(level_num: int) -> dict:
    """Return parametric configuration for a given level (1..120)."""
    if 1 <= level_num <= 10:
        grid = 3 if level_num <= 5 else 4
        colors = 2
        tier = "free"
    elif 11 <= level_num <= 25:
        grid = 5 if level_num <= 18 else 6
        colors = 3
        tier = "must_cross"
    elif 26 <= level_num <= 40:
        grid = 7 if level_num <= 33 else 8
        colors = 4
        tier = "locked_pegs"
    elif 41 <= level_num <= 60:
        grid = 9 if level_num <= 50 else 10
        colors = 5
        tier = "one_directional"
    elif 61 <= level_num <= 75:
        grid = 11
        colors = 5
        tier = "limited_pulls"
    elif 76 <= level_num <= 90:
        grid = 12
        colors = 6
        tier = "adjacency"
    else:
        grid = 12
        colors = 6
        tier = "symmetry"
    return {"grid": grid, "colors": colors, "tier": tier}


def apply_pull(board: list[list[int]], pull: dict) -> list[list[int]]:
    """Return a new board with the given horizontal thread pull applied."""
    new_board = [row[:] for row in board]
    r = pull["row"]
    c1 = min(pull["col_start"], pull["col_end"])
    c2 = max(pull["col_start"], pull["col_end"])
    color = pull["color"]
    for c in range(c1, c2 + 1):
        new_board[r][c] = color
    return new_board


def is_pull_valid(
    pull: dict,
    grid_size: int,
    constraints: dict,
) -> bool:
    """Check if a pull respects locked pegs and direction rules."""
    r = pull["row"]
    cs = pull["col_start"]
    ce = pull["col_end"]
    if not (0 <= r < grid_size and 0 <= cs < grid_size and 0 <= ce < grid_size):
        return False

    c1, c2 = min(cs, ce), max(cs, ce)
    locked_set = {(p[0], p[1]) for p in constraints.get("locked_pegs", [])}
    for c in range(c1, c2 + 1):
        if (r, c) in locked_set:
            return False

    direction = 1 if cs <= ce else -1
    for rule in constraints.get("direction_rules", []):
        if rule.get("row") == r:
            req_dir = rule.get("dir")
            if req_dir == "L2R" and direction != 1:
                return False
            if req_dir == "R2L" and direction != -1:
                return False
        if rule.get("color") == pull["color"]:
            req_dir = rule.get("dir")
            if req_dir == "L2R" and direction != 1:
                return False
            if req_dir == "R2L" and direction != -1:
                return False
    return True


def check_adjacency(board: list[list[int]], adjacency_rules: list) -> bool:
    """Return True if no forbidden orthogonal color pairs appear on the board."""
    if not adjacency_rules:
        return True
    forbidden = {tuple(sorted(pair)) for pair in adjacency_rules}
    n = len(board)
    for r in range(n):
        for c in range(n):
            v = board[r][c]
            if v <= 0:
                continue
            if r + 1 < n and board[r + 1][c] > 0:
                if tuple(sorted((v, board[r + 1][c]))) in forbidden:
                    return False
            if c + 1 < n and board[r][c + 1] > 0:
                if tuple(sorted((v, board[r][c + 1]))) in forbidden:
                    return False
    return True


def check_must_cross(pulls: list[dict], must_cross: list) -> bool:
    """Return True if every [r, c] in must_cross is crossed by at least one pull."""
    if not must_cross:
        return True
    crossed = set()
    for p in pulls:
        r = p["row"]
        c1 = min(p["col_start"], p["col_end"])
        c2 = max(p["col_start"], p["col_end"])
        for c in range(c1, c2 + 1):
            crossed.add((r, c))
    return all((pt[0], pt[1]) in crossed for pt in must_cross)


def solve_backtracking(
    grid_size: int,
    target: list[list[int]],
    constraints: dict,
    max_pulls: int,
) -> list[dict] | None:
    """Backtracking solver that finds a valid pull sequence <= max_pulls.

    Decomposes row-by-row for speed while respecting global max_pulls,
    locked_pegs, direction_rules, must_cross, and adjacency_rules.
    """
    locked_set = {(p[0], p[1]) for p in constraints.get("locked_pegs", [])}
    dir_rules = constraints.get("direction_rules", [])
    must_cross_set = {(p[0], p[1]) for p in constraints.get("must_cross", [])}

    def row_direction_for(r: int, color: int) -> int:
        # 0 = any, 1 = L2R, -1 = R2L, 2 = impossible
        req = 0
        for rule in dir_rules:
            if rule.get("row") == r or rule.get("color") == color:
                d = 1 if rule.get("dir") == "L2R" else -1
                if req != 0 and req != d:
                    return 2
                req = d
        return req

    def solve_row(r: int, target_row: list[int], budget: int) -> list[dict] | None:
        # Find minimal pulls for row r using BFS / IDDFS over row state
        init_state = tuple(-1 if (r, c) in locked_set else 0 for c in range(grid_size))
        goal_state = tuple(target_row)
        if init_state == goal_state:
            # Check must_cross on this row
            if not any(pt[0] == r for pt in must_cross_set):
                return []

        # Candidate intervals on row r: contiguous non-locked segments of colors present in goal
        valid_spans = []
        colors_in_row = {c for c in target_row if c > 0}
        for c1 in range(grid_size):
            if (r, c1) in locked_set:
                continue
            for c2 in range(c1, grid_size):
                if (r, c2) in locked_set:
                    break
                for color in colors_in_row:
                    # Only consider spans where at least one cell in target_row has this color
                    if not any(target_row[c] == color for c in range(c1, c2 + 1)):
                        continue
                    req_dir = row_direction_for(r, color)
                    if req_dir == 2:
                        continue
                    cs, ce = (c1, c2) if req_dir != -1 else (c2, c1)
                    valid_spans.append((c1, c2, cs, ce, color))

        # Prefer spans that match maximal contiguous runs in goal_state
        visited: dict[tuple, int] = {}

        def dfs_row(state: tuple, depth: int, limit: int, path: list[dict]) -> list[dict] | None:
            if state == goal_state:
                # Verify must_cross for row r
                crossed_cols = set()
                for p in path:
                    a, b = min(p["col_start"], p["col_end"]), max(p["col_start"], p["col_end"])
                    for cc in range(a, b + 1):
                        crossed_cols.add(cc)
                if all((r, cc) not in must_cross_set or cc in crossed_cols for cc in range(grid_size)):
                    return path
                return None
            if depth >= limit:
                return None
            if visited.get(state, 999) <= depth:
                return None
            visited[state] = depth

            # Find first mismatched cell to prune branching
            mismatch_idx = next(i for i in range(grid_size) if state[i] != goal_state[i])
            target_color = goal_state[mismatch_idx]
            candidates = [
                sp for sp in valid_spans
                if sp[0] <= mismatch_idx <= sp[1] and sp[4] == target_color
            ]
            # Sort wider spans first (helps layered weaves finish in fewer pulls)
            candidates.sort(key=lambda sp: -(sp[1] - sp[0]))

            for c1, c2, cs, ce, color in candidates:
                nxt = list(state)
                changed = False
                for cc in range(c1, c2 + 1):
                    if nxt[cc] != color:
                        nxt[cc] = color
                        changed = True
                if not changed:
                    continue
                pull = {"row": r, "col_start": cs, "col_end": ce, "color": color}
                res = dfs_row(tuple(nxt), depth + 1, limit, path + [pull])
                if res is not None:
                    return res
            return None

        for lim in range(1, min(budget, grid_size) + 1):
            visited.clear()
            res = dfs_row(init_state, 0, lim, [])
            if res is not None:
                return res
        return None

    all_pulls: list[dict] = []
    remaining = max_pulls
    for r in range(grid_size):
        row_sol = solve_row(r, target[r], remaining)
        if row_sol is None:
            return None
        all_pulls.extend(row_sol)
        remaining -= len(row_sol)

    if len(all_pulls) > max_pulls:
        return None
    if not check_adjacency(target, constraints.get("adjacency_rules", [])):
        return None
    if not check_must_cross(all_pulls, constraints.get("must_cross", [])):
        return None
    return all_pulls


def generate_level(seed: int, level_num: int) -> dict:
    """Generate and validate a single level deterministically from (seed, level_num)."""
    rng = random.Random(seed * 10007 + level_num * 313)
    params = get_level_params(level_num)
    n = params["grid"]
    num_colors = params["colors"]
    tier = params["tier"]

    for attempt in range(50):
        locked_pegs = []
        direction_rules = []
        adjacency_rules = []
        must_cross = []
        symmetry = ""

        if tier == "locked_pegs":
            num_locked = 1 if n <= 7 else 2
            while len(locked_pegs) < num_locked:
                r = rng.randrange(n)
                c = rng.randrange(1, n - 1)
                if [r, c] not in locked_pegs:
                    locked_pegs.append([r, c])

        if tier == "one_directional":
            # Lock direction on 2-3 rows
            rows = rng.sample(range(n), k=min(3, n))
            for r in rows:
                direction_rules.append({"row": r, "dir": rng.choice(["L2R", "R2L"])})

        if tier == "adjacency":
            # 1-2 forbidden orthogonal color pairs
            c1, c2 = rng.sample(range(1, num_colors + 1), 2)
            adjacency_rules.append([c1, c2])

        if tier == "symmetry":
            symmetry = rng.choice(["vertical", "horizontal"])

        constraints = {
            "locked_pegs": locked_pegs,
            "direction_rules": direction_rules,
            "max_pulls": 999,
            "adjacency_rules": adjacency_rules,
            "must_cross": must_cross,
            "symmetry": symmetry,
        }

        locked_set = {(p[0], p[1]) for p in locked_pegs}
        board = [[-1 if (r, c) in locked_set else 0 for c in range(n)] for r in range(n)]

        # Constructively build a rich woven target pattern
        for r in range(n):
            if symmetry == "horizontal" and r >= (n + 1) // 2:
                board[r] = board[n - 1 - r][:]
                continue

            # Split row by locked pegs into contiguous segments
            segments = []
            start = 0
            for c in range(n):
                if (r, c) in locked_set:
                    if start < c:
                        segments.append((start, c - 1))
                    start = c + 1
            if start < n:
                segments.append((start, n - 1))

            for seg_start, seg_end in segments:
                seg_len = seg_end - seg_start + 1
                # Pick 1 to 3 color runs per segment
                num_runs = 1 if seg_len <= 2 else rng.randint(1, min(3, max(2, seg_len // 2)))
                if symmetry == "vertical":
                    # Build left half and mirror
                    mid = (n + 1) // 2
                    for c in range(seg_start, min(seg_end + 1, mid)):
                        color = rng.randint(1, num_colors)
                        board[r][c] = color
                        mirror_c = n - 1 - c
                        if (r, mirror_c) not in locked_set:
                            board[r][mirror_c] = color
                else:
                    cuts = sorted(rng.sample(range(seg_start + 1, seg_end + 1), k=min(num_runs - 1, seg_end - seg_start)))
                    bounds = [seg_start] + cuts + [seg_end + 1]
                    for idx in range(len(bounds) - 1):
                        color = rng.randint(1, num_colors)
                        for c in range(bounds[idx], bounds[idx + 1]):
                            board[r][c] = color

        # Ensure every non-locked cell has a color 1..num_colors
        for r in range(n):
            for c in range(n):
                if (r, c) not in locked_set and board[r][c] <= 0:
                    board[r][c] = rng.randint(1, num_colors)

        # Enforce adjacency rules on target if active
        if adjacency_rules:
            forbidden = {tuple(sorted(pair)) for pair in adjacency_rules}
            for r in range(n):
                for c in range(n):
                    if (r, c) in locked_set:
                        continue
                    bad = True
                    for _ in range(12):
                        v = board[r][c]
                        conflict = False
                        if r > 0 and board[r - 1][c] > 0 and tuple(sorted((v, board[r - 1][c]))) in forbidden:
                            conflict = True
                        if c > 0 and board[r][c - 1] > 0 and tuple(sorted((v, board[r][c - 1]))) in forbidden:
                            conflict = True
                        if not conflict:
                            bad = False
                            break
                        board[r][c] = rng.randint(1, num_colors)
                    if bad:
                        board[r][c] = 1

        if tier == "must_cross":
            # Pick 1 cell that must be crossed
            mr, mc = rng.randrange(n), rng.randrange(n)
            must_cross = [[mr, mc]]
            constraints["must_cross"] = must_cross

        # Solve with backtracking solver to find exact minimal solution_path
        budget = n * 4
        solution = solve_backtracking(n, board, constraints, budget)
        if solution is None or len(solution) == 0:
            continue

        # Set max_pulls based on tier
        if tier == "limited_pulls":
            max_pulls = len(solution)
        elif tier == "free":
            max_pulls = len(solution) + 4
        else:
            max_pulls = len(solution) + 2

        constraints["max_pulls"] = max_pulls

        # Re-verify solution under final max_pulls
        verified = solve_backtracking(n, board, constraints, max_pulls)
        if verified is None:
            continue

        # Verify forward simulation matches target
        sim = [[-1 if (r, c) in locked_set else 0 for c in range(n)] for r in range(n)]
        for pull in verified:
            if not is_pull_valid(pull, n, constraints):
                sim = None
                break
            sim = apply_pull(sim, pull)
        if sim != board:
            continue

        return {
            "seed": seed,
            "level": level_num,
            "grid": n,
            "colors": num_colors,
            "target": board,
            "constraints": constraints,
            "solution_path": verified,
        }

    raise RuntimeError(f"Failed to generate valid level {level_num} after 50 attempts")


def write_weavers_notes():
    NOTES_DIR.mkdir(parents=True, exist_ok=True)
    notes = [
        {"level": 10, "text": "The warp resists. Count your threads before you pull."},
        {"level": 20, "text": "A crossed peg remembers the weight of the hand."},
        {"level": 30, "text": "Some pegs will not yield. Work around the knots."},
        {"level": 40, "text": "Walnut darkens where the shuttle passes most often."},
        {"level": 50, "text": "You've wove more than you know."},
        {"level": 60, "text": "One direction only. The grain does not like to turn back."},
        {"level": 70, "text": "Fewer threads, cleaner cloth. Leave nothing wasted."},
        {"level": 80, "text": "Madder and indigo argue if laid side by side."},
        {"level": 90, "text": "Fold the pattern in your mind before you touch the frame."},
        {"level": 100, "text": "The loom is quiet. You earned that."},
    ]
    with open(NOTES_DIR / "weavers_notes.json", "w", encoding="utf-8") as f:
        json.dump({"notes": notes}, f, indent=2)


def main():
    LEVELS_DIR.mkdir(parents=True, exist_ok=True)
    base_seed = 42071
    for lvl in range(1, 121):
        data = generate_level(base_seed + lvl, lvl)
        out_path = LEVELS_DIR / f"level_{lvl:03d}.json"
        with open(out_path, "w", encoding="utf-8") as f:
            json.dump(data, f, separators=(",", ":"))
    write_weavers_notes()
    total_bytes = sum(p.stat().st_size for p in LEVELS_DIR.glob("level_*.json"))
    print(f"Generated and validated 120 levels. Total size: {total_bytes / 1024:.1f} KB")


if __name__ == "__main__":
    main()
