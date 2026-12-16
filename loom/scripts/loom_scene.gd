extends Control
## Playable Loom scene: single-screen grid, drag-to-weave threads, target preview, frays, and settings tag.

const LOOM_AREA := Rect2(36.0, 220.0, 390.0, 390.0)
const TARGET_AREA := Rect2(456.0, 265.0, 228.0, 228.0)

var logic := LoomLogic.new()
var anim := ThreadAnim.new()

var level_num: int = 1
var level_data: Dictionary = {}
var selected_color: int = 1
var is_daily_mode: bool = false

# Drag state
var _dragging: bool = false
var _drag_row: int = -1
var _drag_start_col: int = -1
var _drag_curr_col: int = -1
var _drag_pointer_pos: Vector2 = Vector2.ZERO
var _drag_lerp_pos: Vector2 = Vector2.ZERO
var _last_crossed_col: int = -1

# Seeded lived-in peg details
var _dark_peg := Vector2i(-1, -1)
var _irregular_peg := Vector2i(-1, -1)

# Completion & tension state
var _completed: bool = false
var _stitch_alpha: float = 0.0
var _complete_timer: float = 0.0
var _creak_timer: float = 0.0
var _creak_interval: float = 3.5

# Textures
var _tex_frame: Texture2D
var _tex_peg: Texture2D
var _tex_peg_dark: Texture2D
var _tex_peg_irregular: Texture2D
var _tex_peg_locked: Texture2D
var _tex_fray_stub: Texture2D
var _tex_stitch: Texture2D
var _tex_threads: Dictionary = {}

@onready var _lbl_level: Label = $TopBar/LevelLabel
@onready var _lbl_threads: Label = $TopBar/ThreadDotsLabel
@onready var _btn_tag: TextureButton = $TopBar/CareTagButton
@onready var _btn_fray: Button = $BottomBar/FrayButton
@onready var _btn_skip: Button = $BottomBar/SkipButton
@onready var _btn_book: Button = $BottomBar/BookButton
@onready var _color_bar: HBoxContainer = $ColorBar
@onready var _settings_panel: PanelContainer = $SettingsPopup
@onready var _btn_sound: Button = $SettingsPopup/VBox/SoundButton
@onready var _btn_haptics: Button = $SettingsPopup/VBox/HapticsButton
@onready var _note_panel: PanelContainer = $WeaversNoteCard
@onready var _note_label: Label = $WeaversNoteCard/VBox/NoteText
@onready var _note_close: Button = $WeaversNoteCard/VBox/NoteCloseButton


func _ready() -> void:
	add_child(anim)
	_load_textures()
	_btn_tag.pressed.connect(_on_care_tag_pressed)
	_btn_fray.pressed.connect(_on_fray_pressed)
	_btn_skip.pressed.connect(_on_skip_pressed)
	_btn_book.pressed.connect(_on_book_pressed)
	_btn_sound.pressed.connect(_on_sound_toggle)
	_btn_haptics.pressed.connect(_on_haptics_toggle)
	_note_close.pressed.connect(func(): _note_panel.visible = false)
	Monetization.rewarded_ad_completed.connect(_on_rewarded_ad_completed)

	_settings_panel.visible = false
	_note_panel.visible = false

	if level_data.is_empty():
		load_level(GameState.current_level)
	else:
		_init_board_from_data()


func setup_level(lvl: int, custom_data: Dictionary = {}) -> void:
	level_num = lvl
	level_data = custom_data
	is_daily_mode = bool(custom_data.get("is_daily", false))


func load_level(lvl: int) -> void:
	level_num = lvl
	GameState.current_level = lvl
	GameState.frays_remaining = GameState.MAX_FRAYS
	is_daily_mode = false
	level_data = GameState.load_level_data(lvl)
	_init_board_from_data()


func _init_board_from_data() -> void:
	if level_data.is_empty():
		return
	GameState.frays_remaining = GameState.MAX_FRAYS
	logic.init_from_level(level_data)
	selected_color = 1
	_completed = false
	_stitch_alpha = 0.0
	_complete_timer = 0.0
	_creak_timer = 0.0
	anim.settle_active = false
	anim.settle_offset_y = 0.0

	var rng := RandomNumberGenerator.new()
	rng.seed = int(level_data.get("seed", level_num)) + level_num * 37
	_dark_peg = Vector2i(rng.randi_range(0, logic.grid_size - 1), rng.randi_range(0, logic.grid_size - 1))
	_irregular_peg = Vector2i(rng.randi_range(0, logic.grid_size - 1), rng.randi_range(0, logic.grid_size - 1))
	if _irregular_peg == _dark_peg and logic.grid_size > 1:
		_irregular_peg.x = (_dark_peg.x + 1) % logic.grid_size

	_build_color_buttons()
	_refresh_hud()
	queue_redraw()


func _load_textures() -> void:
	_tex_frame = load("res://assets/frame/loom_frame.png")
	_tex_peg = load("res://assets/frame/peg.png")
	_tex_peg_dark = load("res://assets/frame/peg_dark.png")
	_tex_peg_irregular = load("res://assets/frame/peg_irregular.png")
	_tex_peg_locked = load("res://assets/frame/peg_locked.png")
	_tex_fray_stub = load("res://assets/ui/fray_stub.png")
	_tex_stitch = load("res://assets/ui/stitch_mark.png")
	for i in range(1, 7):
		_tex_threads[i] = load("res://assets/threads/thread_%d.png" % i)


func _build_color_buttons() -> void:
	for child in _color_bar.get_children():
		child.queue_free()
	for c in range(1, logic.num_colors + 1):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(48, 48)
		btn.text = "●" if c == selected_color else ""
		var sb := StyleBoxFlat.new()
		sb.bg_color = GameState.THREAD_PALETTE.get(c, Color.GRAY)
		sb.border_color = GameState.COLOR_WALNUT if c == selected_color else Color(0, 0, 0, 0)
		sb.set_border_width_all(3 if c == selected_color else 0)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_color_override("font_color", GameState.COLOR_LINEN)
		var color_idx := c
		btn.pressed.connect(func():
			selected_color = color_idx
			GameState.play_sfx("peg_tap")
			_build_color_buttons()
		)
		_color_bar.add_child(btn)


func _refresh_hud() -> void:
	_lbl_level.text = "Daily Loom" if is_daily_mode else ("Level %03d" % level_num)

	# 5 thread dots at top (filled = remaining pulls, empty = used)
	var total_dots := 5
	var rem := logic.get_remaining_pulls()
	var max_p := maxi(1, logic.max_pulls)
	var filled := clampi(int(ceil(float(rem) / float(max_p) * float(total_dots))), 0, total_dots)
	if rem == 0:
		filled = 0
	var dots_str := ""
	for i in range(total_dots):
		dots_str += "●" if i < filled else "○"
	_lbl_threads.text = "Threads: " + dots_str

	if rem == 0 and GameState.frays_remaining <= 0 and not _completed:
		_btn_fray.text = "Re-warp"
		_btn_fray.disabled = false
	else:
		_btn_fray.text = "Fray ×%d" % GameState.frays_remaining
		_btn_fray.disabled = GameState.frays_remaining <= 0 or logic.pulls_history.is_empty() or _completed

	_btn_sound.text = "Sound: On" if GameState.sound_enabled else "Sound: Off"
	_btn_haptics.text = "Haptics: On" if GameState.haptics_enabled else "Haptics: Off"


func _process(delta: float) -> void:
	anim.step_frame()

	if _dragging:
		# Lerp dragged thread position
		_drag_lerp_pos = _drag_lerp_pos.lerp(_drag_pointer_pos, 0.45)

	if not _completed:
		# Tension creaks when >70% of threads placed (audio only, every 3-4 s)
		if logic.get_fill_ratio() > 0.70:
			_creak_timer += delta
			if _creak_timer >= _creak_interval:
				_creak_timer = 0.0
				_creak_interval = randf_range(3.0, 4.0)
				GameState.play_sfx("loom_creak")
	else:
		_stitch_alpha = minf(1.0, _stitch_alpha + delta * 2.5)
		_complete_timer += delta
		if _complete_timer >= 1.2:
			_advance_after_complete()

	queue_redraw()


func _input(event: InputEvent) -> void:
	if _completed or _settings_panel.visible or _note_panel.visible:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var local_pos := get_local_mouse_position()
		if event.pressed:
			var cell := _pos_to_cell(local_pos)
			if cell.x >= 0:
				_dragging = true
				_drag_row = cell.y
				_drag_start_col = cell.x
				_drag_curr_col = cell.x
				_last_crossed_col = cell.x
				_drag_pointer_pos = local_pos
				_drag_lerp_pos = local_pos
				anim.trigger_peg_squish(_drag_row, _drag_start_col)
				GameState.play_sfx("thread_thock")
		else:
			if _dragging:
				_finish_drag()

	elif event is InputEventMouseMotion and _dragging:
		var local_pos := get_local_mouse_position()
		_drag_pointer_pos = local_pos
		var col := _x_to_col(local_pos.x)
		_drag_curr_col = col
		if _drag_curr_col != _last_crossed_col:
			_last_crossed_col = _drag_curr_col
			anim.trigger_peg_squish(_drag_row, _drag_curr_col)
			GameState.play_sfx("thread_thock")


func _finish_drag() -> void:
	_dragging = false
	var start_px := _cell_center(_drag_row, _drag_start_col)
	var end_px := _cell_center(_drag_row, _drag_curr_col)

	var ok := logic.apply_pull(_drag_row, _drag_start_col, _drag_curr_col, selected_color)
	if ok:
		GameState.play_sfx("thread_snap")
		GameState.vibrate_ms(10)
		anim.trigger_snap_back(end_px, end_px, _drag_row, selected_color)
		_refresh_hud()
		if PatternMatcher.is_pattern_matched(logic):
			_trigger_level_complete()
	else:
		# Wrong pull: 2-3 tiny 8x12 fiber stub sprites pop out for 6 frames + 2-frame snap back
		GameState.play_sfx("peg_tap")
		anim.trigger_fray_stubs(_drag_lerp_pos)
		anim.trigger_snap_back(_drag_lerp_pos, start_px, _drag_row, selected_color)


func _trigger_level_complete() -> void:
	_completed = true
	_complete_timer = 0.0
	anim.trigger_settle()
	GameState.play_sfx("loom_creak")
	GameState.vibrate_ms(30)
	if not is_daily_mode:
		GameState.mark_level_complete(level_num)
		PatternBook.save_completed_swatch(level_num, logic.target)
	_refresh_hud()


func _advance_after_complete() -> void:
	set_process(false)
	GameState.play_sfx("swatch_turn")
	if is_daily_mode:
		GameState.request_scene("swatch_book", {})
		return

	var note := GameState.get_note_for_level(level_num)
	if not note.is_empty():
		_note_label.text = note
		_note_panel.visible = true
		await _note_close.pressed

	var next_lvl := level_num + 1
	if next_lvl > GameState.MAX_LEVELS:
		GameState.request_scene("pattern_book", {})
	else:
		GameState.request_scene("loom", {"level": next_lvl, "transition": true})


func _on_fray_pressed() -> void:
	if _completed:
		return
	if logic.get_remaining_pulls() == 0 and GameState.frays_remaining <= 0:
		GameState.play_sfx("swatch_turn")
		load_level(level_num)
		return
	if GameState.frays_remaining <= 0:
		return
	var undone := logic.undo_fray()
	if not undone.is_empty():
		GameState.frays_remaining -= 1
		GameState.play_sfx("peg_tap")
		GameState.vibrate_ms(15)
		var end_px := _cell_center(int(undone["row"]), int(undone["col_end"]))
		anim.trigger_fray_stubs(end_px)
		_refresh_hud()


func _on_skip_pressed() -> void:
	if _completed:
		return
	Monetization.show_rewarded_ad("skip_level")


func _on_rewarded_ad_completed(reward_type: String) -> void:
	if reward_type == "skip_level" and not is_daily_mode:
		GameState.mark_level_complete(level_num)
		var next_lvl := mini(level_num + 1, GameState.MAX_LEVELS)
		GameState.play_sfx("swatch_turn")
		GameState.request_scene("loom", {"level": next_lvl, "transition": true})


func _on_book_pressed() -> void:
	GameState.play_sfx("swatch_turn")
	GameState.request_scene("swatch_book", {})


func _on_care_tag_pressed() -> void:
	GameState.play_sfx("peg_tap")
	_settings_panel.visible = not _settings_panel.visible
	_refresh_hud()


func _on_sound_toggle() -> void:
	GameState.toggle_sound()
	GameState.play_sfx("peg_tap")
	_refresh_hud()


func _on_haptics_toggle() -> void:
	GameState.toggle_haptics()
	GameState.play_sfx("peg_tap")
	_refresh_hud()


func _x_to_col(x_pos: float) -> int:
	var pad := 24.0
	var inner_x := LOOM_AREA.position.x + pad
	var inner_w := LOOM_AREA.size.x - pad * 2.0
	var step := inner_w / float(maxi(1, logic.grid_size))
	return clampi(int((x_pos - inner_x) / step), 0, logic.grid_size - 1)


func _pos_to_cell(pos: Vector2) -> Vector2i:
	var pad := 24.0
	var inner := Rect2(LOOM_AREA.position + Vector2(pad, pad), LOOM_AREA.size - Vector2(pad * 2.0, pad * 2.0))
	if not inner.has_point(pos) or logic.grid_size <= 0:
		return Vector2i(-1, -1)
	var step := inner.size.x / float(logic.grid_size)
	var c := clampi(int((pos.x - inner.position.x) / step), 0, logic.grid_size - 1)
	var r := clampi(int((pos.y - inner.position.y) / step), 0, logic.grid_size - 1)
	return Vector2i(c, r)


func _cell_center(r: int, c: int) -> Vector2:
	var pad := 24.0
	var inner_size := LOOM_AREA.size.x - pad * 2.0
	var step := inner_size / float(maxi(1, logic.grid_size))
	return LOOM_AREA.position + Vector2(pad + (float(c) + 0.5) * step, pad + (float(r) + 0.5) * step)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, LOOM_AREA.position + Vector2(4, -10), "THE LOOM", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GameState.COLOR_WALNUT)
		draw_string(font, TARGET_AREA.position + Vector2(2, -10), "TARGET", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GameState.COLOR_WALNUT)

	# 1. Loom walnut frame
	if _tex_frame != null:
		draw_texture_rect(_tex_frame, LOOM_AREA, false)

	var n := logic.grid_size
	if n <= 0:
		return

	var pad := 24.0
	var step := (LOOM_AREA.size.x - pad * 2.0) / float(n)
	var thread_h := clampf(step * 0.42, 6.0, 14.0)

	# 2. Placed threads on loom (shifted by settle_offset_y on completion)
	for r in range(n):
		var c := 0
		while c < n:
			var col_id := int(logic.board[r][c])
			if col_id <= 0:
				c += 1
				continue
			var c_end := c
			while c_end + 1 < n and int(logic.board[r][c_end + 1]) == col_id:
				c_end += 1
			var p1 := _cell_center(r, c)
			var p2 := _cell_center(r, c_end)
			var rect := Rect2(
				p1.x - step * 0.32,
				p1.y - thread_h * 0.5 + anim.settle_offset_y,
				(p2.x - p1.x) + step * 0.64,
				thread_h
			)
			var t_tex: Texture2D = _tex_threads.get(col_id, null)
			if t_tex != null:
				draw_texture_rect(t_tex, rect, false)
			c = c_end + 1

	# 3. Active dragged thread (1-2 px stretch while held)
	if _dragging:
		var p_start := _cell_center(_drag_row, _drag_start_col)
		var stretch := 1.5
		var x_min := minf(p_start.x, _drag_lerp_pos.x) - stretch
		var x_max := maxf(p_start.x, _drag_lerp_pos.x) + stretch
		var drag_rect := Rect2(x_min, p_start.y - thread_h * 0.5, maxf(12.0, x_max - x_min), thread_h)
		var d_tex: Texture2D = _tex_threads.get(selected_color, null)
		if d_tex != null:
			draw_texture_rect(d_tex, drag_rect, false)

	# 3b. Active 2-frame snap-backs
	for sn in anim.active_snaps:
		var t := float(sn["frames_left"]) / 2.0
		var curr_end: Vector2 = sn["end"].lerp(sn["start"], t)
		var p_row := _cell_center(int(sn["row"]), 0).y
		var x_a := minf(sn["start"].x, curr_end.x)
		var x_b := maxf(sn["start"].x, curr_end.x)
		var s_rect := Rect2(x_a, p_row - thread_h * 0.5, maxf(10.0, x_b - x_a), thread_h)
		var s_tex: Texture2D = _tex_threads.get(int(sn["color"]), null)
		if s_tex != null:
			draw_texture_rect(s_tex, s_rect, false)

	# 3c. Level 1 first-move stitched guide (disappears after first pull)
	if level_num == 1 and logic.pulls_history.is_empty() and not _dragging and n >= 2:
		var g_start := _cell_center(0, 0)
		var g_end := _cell_center(0, n - 1)
		draw_dashed_line(g_start, g_end, GameState.COLOR_ACCENT, 2.0, 6.0)
		if font != null:
			draw_string(font, LOOM_AREA.position + Vector2(24, LOOM_AREA.size.y - 8), "Drag thread across pegs", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GameState.COLOR_ACCENT)

	# 4. Pegs (with 1 px squish, 1 dark "used more" peg, 1 irregular peg, locked pegs)
	var peg_size := clampf(step * 0.38, 10.0, 22.0)
	for r in range(n):
		for c in range(n):
			var center := _cell_center(r, c)
			var squish := anim.get_peg_squish_px(r, c)
			var p_rect := Rect2(
				center.x - peg_size * 0.5,
				center.y - (peg_size - squish) * 0.5,
				peg_size,
				peg_size - squish
			)
			var tex := _tex_peg
			if logic.is_peg_locked(r, c):
				tex = _tex_peg_locked
			elif Vector2i(r, c) == _dark_peg:
				tex = _tex_peg_dark
			elif Vector2i(r, c) == _irregular_peg:
				tex = _tex_peg_irregular
			if tex != null:
				draw_texture_rect(tex, p_rect, false)

	# 4b. Constraint cues (must_cross ring, direction arrows, symmetry fold)
	for mc in logic.constraints.get("must_cross", []):
		var mc_pos := _cell_center(int(mc[0]), int(mc[1]))
		draw_arc(mc_pos, peg_size * 0.72, 0.0, TAU, 16, GameState.COLOR_ACCENT, 1.5)
	if font != null:
		for rule in logic.constraints.get("direction_rules", []):
			if rule.has("row"):
				var rr := int(rule["row"])
				var arrow := "▸" if str(rule.get("dir", "")) == "L2R" else "◂"
				var r_pos := _cell_center(rr, 0)
				draw_string(font, Vector2(LOOM_AREA.position.x + 6, r_pos.y + 5), arrow, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GameState.COLOR_ACCENT)
	var sym := str(logic.constraints.get("symmetry", ""))
	if sym == "vertical":
		var mid_x := LOOM_AREA.position.x + LOOM_AREA.size.x * 0.5
		draw_dashed_line(Vector2(mid_x, LOOM_AREA.position.y + 20), Vector2(mid_x, LOOM_AREA.position.y + LOOM_AREA.size.y - 20), Color(0.36, 0.25, 0.2, 0.35), 1.5, 5.0)
	elif sym == "horizontal":
		var mid_y := LOOM_AREA.position.y + LOOM_AREA.size.y * 0.5
		draw_dashed_line(Vector2(LOOM_AREA.position.x + 20, mid_y), Vector2(LOOM_AREA.position.x + LOOM_AREA.size.x - 20, mid_y), Color(0.36, 0.25, 0.2, 0.35), 1.5, 5.0)

	# 5. Fray stub one-shot sprites (8x12 px for 6 frames)
	if _tex_fray_stub != null:
		for stub in anim.fray_stubs:
			var pos: Vector2 = stub["pos"]
			draw_texture_rect(_tex_fray_stub, Rect2(pos - Vector2(4, 6), Vector2(8, 12)), false)

	# 6. Target pattern on right
	draw_rect(TARGET_AREA, GameState.COLOR_WALNUT, false, 3.0)
	var t_pad := 10.0
	var t_step := (TARGET_AREA.size.x - t_pad * 2.0) / float(n)
	for r in range(n):
		for c in range(n):
			var val := int(logic.target[r][c])
			var cell_rect := Rect2(
				TARGET_AREA.position.x + t_pad + float(c) * t_step,
				TARGET_AREA.position.y + t_pad + float(r) * t_step,
				t_step - 1.0,
				t_step - 1.0
			)
			if val > 0:
				draw_rect(cell_rect, GameState.THREAD_PALETTE.get(val, GameState.COLOR_LINEN), true)
			elif val == -1:
				draw_rect(cell_rect, GameState.COLOR_PEG, true)

	# 7. Small X stitch mark fading in bottom-right of target pattern
	if _stitch_alpha > 0.0 and _tex_stitch != null:
		var s_rect := Rect2(
			TARGET_AREA.position + TARGET_AREA.size - Vector2(26, 26),
			Vector2(24, 24)
		)
		draw_texture_rect(_tex_stitch, s_rect, false, Color(1, 1, 1, _stitch_alpha))
