class_name ThreadAnim
extends Node
## Hand-rolled micro-animations (no physics engine, no springs, no particles).

# Peg squish: Vector2i(r, c) -> remaining frames (starts at 3, squishes 1 px vertically)
var peg_squish: Dictionary = {}

# Snap-back: Array of {pos: Vector2, target: Vector2, frames_left: int, color: int, row: int}
var active_snaps: Array = []

# Fray stubs: Array of {pos: Vector2, vel: Vector2, frames_left: int}
var fray_stubs: Array = []

# Level complete settle: 0..8 frames, shifts all threads 1 px down
var settle_active: bool = false
var settle_frames: int = 0
var settle_offset_y: float = 0.0


func trigger_peg_squish(r: int, c: int) -> void:
	peg_squish[Vector2i(r, c)] = 3


func get_peg_squish_px(r: int, c: int) -> float:
	return 1.0 if int(peg_squish.get(Vector2i(r, c), 0)) > 0 else 0.0


func trigger_snap_back(start_pos: Vector2, end_pos: Vector2, row: int, color: int) -> void:
	# Snap back in exactly 2 frames. No spring. No bounce.
	active_snaps.append({
		"start": start_pos,
		"end": end_pos,
		"frames_left": 2,
		"row": row,
		"color": color,
	})


func trigger_fray_stubs(origin: Vector2) -> void:
	# 2-3 tiny 8x12 px fiber stub sprites pop out for 6 frames. One-shot.
	var count := 3
	for i in range(count):
		var angle := -0.6 + float(i) * 0.6
		fray_stubs.append({
			"pos": origin,
			"vel": Vector2(cos(angle) * 2.2, sin(angle) * 2.2 - 1.0),
			"frames_left": 6,
		})


func trigger_settle() -> void:
	settle_active = true
	settle_frames = 0
	settle_offset_y = 0.0


func step_frame() -> void:
	# 1. Decay peg squish (1 px for 3 frames)
	var to_erase: Array = []
	for key in peg_squish.keys():
		var rem: int = int(peg_squish[key]) - 1
		if rem <= 0:
			to_erase.append(key)
		else:
			peg_squish[key] = rem
	for k in to_erase:
		peg_squish.erase(k)

	# 2. Step 2-frame snap-backs
	for i in range(active_snaps.size() - 1, -1, -1):
		active_snaps[i]["frames_left"] -= 1
		if active_snaps[i]["frames_left"] <= 0:
			active_snaps.remove_at(i)

	# 3. Step 6-frame fray stubs
	for i in range(fray_stubs.size() - 1, -1, -1):
		fray_stubs[i]["pos"] += fray_stubs[i]["vel"]
		fray_stubs[i]["frames_left"] -= 1
		if fray_stubs[i]["frames_left"] <= 0:
			fray_stubs.remove_at(i)

	# 4. Step 8-frame level complete settle (1 px down over 8 frames)
	if settle_active:
		if settle_frames < 8:
			settle_frames += 1
			settle_offset_y = float(settle_frames) / 8.0
		else:
			settle_offset_y = 1.0
