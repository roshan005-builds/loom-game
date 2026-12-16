"""Verify all 120 level JSONs, constraints, solution paths, and res:// asset references."""

import json
import re
from pathlib import Path
from generate_levels import apply_pull, is_pull_valid, check_adjacency, check_must_cross

ROOT = Path(__file__).resolve().parent.parent / "loom"


def main():
    levels = sorted((ROOT / "data" / "levels").glob("level_*.json"))
    assert len(levels) == 120, f"Expected 120 levels, got {len(levels)}"
    for p in levels:
        d = json.loads(p.read_text(encoding="utf-8"))
        n = d["grid"]
        c = d["constraints"]
        locked = {(pt[0], pt[1]) for pt in c.get("locked_pegs", [])}
        board = [[-1 if (r, col) in locked else 0 for col in range(n)] for r in range(n)]
        sol = d["solution_path"]
        assert len(sol) <= c["max_pulls"], f"{p.name}: exceeds max_pulls"
        for pull in sol:
            assert is_pull_valid(pull, n, c), f"{p.name}: invalid pull {pull}"
            board = apply_pull(board, pull)
        assert board == d["target"], f"{p.name}: target mismatch"
        assert check_adjacency(board, c.get("adjacency_rules", [])), f"{p.name}: adjacency fail"
        assert check_must_cross(sol, c.get("must_cross", [])), f"{p.name}: must_cross fail"

    missing = []
    files = (
        list((ROOT / "scripts").glob("*.gd"))
        + list((ROOT / "scenes").glob("*.tscn"))
        + [ROOT / "project.godot"]
    )
    for f in files:
        txt = f.read_text(encoding="utf-8")
        for m in re.findall(r'res://([^\s"\']+)', txt):
            if "%" in m or m.endswith("/"):
                continue
            if not (ROOT / m).exists():
                missing.append((f.name, m))
    assert not missing, f"Missing res:// targets: {missing}"

    total_assets = sum(p.stat().st_size for p in (ROOT / "assets").rglob("*") if p.is_file())
    total_data = sum(p.stat().st_size for p in (ROOT / "data").rglob("*") if p.is_file())
    print(
        f"Verified 120/120 levels, 0 missing res:// refs. "
        f"Assets: {total_assets / 1024:.1f} KB, Data: {total_data / 1024:.1f} KB"
    )


if __name__ == "__main__":
    main()
