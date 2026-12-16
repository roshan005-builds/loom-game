extends Node
## Global singleton managing level progress, frays, settings, audio, haptics, and persistence.

const SAVE_PATH := "user://loom_save.json"
const MAX_LEVELS := 120
const MAX_FRAYS := 3

const COLOR_LINEN := Color("#F2EDE4")
const COLOR_WALNUT := Color("#5C4033")
const COLOR_PEG := Color("#4A332A")
const COLOR_ACCENT := Color("#A0524D")

const THREAD_PALETTE := {
	1: Color("#A0524D"), # Madder red
	2: Color("#3B4C6B"), # Indigo
	3: Color("#C4A96A"), # Oat / undyed
	4: Color("#5B7053"), # Moss green
	5: Color("#6B3A2F"), # Burnt umber
	6: Color("#3A3836"), # Charcoal
}

signal settings_changed
signal scene_requested(scene_name: String, params: Dictionary)

var current_level: int = 1
var unlocked_level: int = 1
var completed_levels: Dictionary = {} # level_str -> true
var frays_remaining: int = MAX_FRAYS
var sound_enabled: bool = true
var haptics_enabled: bool = true
var drone_enabled: bool = false
var ad_free: bool = false
var pattern_pack_unlocked: bool = false

var _sfx_players: Dictionary = {}
var _drone_player: AudioStreamPlayer = null
var _weavers_notes: Array = []


func _ready() -> void:
	_setup_audio()
	_load_notes()
	load_game()


func _setup_audio() -> void:
	var clip_names := [
		"thread_thock",
		"thread_snap",
		"loom_creak",
		"swatch_turn",
		"peg_tap",
	]
	for clip: String in clip_names:
		var path: String = "res://assets/sfx/%s.ogg" % clip
		if ResourceLoader.exists(path):
			var player := AudioStreamPlayer.new()
			player.stream = load(path)
			add_child(player)
			_sfx_players[clip] = player

	var drone_path := "res://assets/sfx/loom_hum.ogg"
	if ResourceLoader.exists(drone_path):
		_drone_player = AudioStreamPlayer.new()
		var stream = load(drone_path)
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		_drone_player.stream = stream
		_drone_player.volume_db = -18.0
		add_child(_drone_player)


func _load_notes() -> void:
	var path := "res://data/notes/weavers_notes.json"
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("notes"):
		_weavers_notes = parsed["notes"]


func get_note_for_level(level_num: int) -> String:
	for entry in _weavers_notes:
		if int(entry.get("level", -1)) == level_num:
			return str(entry.get("text", ""))
	return ""


func play_sfx(clip_name: String) -> void:
	if not sound_enabled:
		return
	var player: AudioStreamPlayer = _sfx_players.get(clip_name, null)
	if player != null:
		player.play()


func update_drone() -> void:
	if _drone_player == null:
		return
	if sound_enabled and drone_enabled:
		if not _drone_player.playing:
			_drone_player.play()
	else:
		if _drone_player.playing:
			_drone_player.stop()


func vibrate_ms(ms: int) -> void:
	if not haptics_enabled:
		return
	if OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(ms)


func load_level_data(level_num: int) -> Dictionary:
	var clamped := clampi(level_num, 1, MAX_LEVELS)
	var path: String = "res://data/levels/level_%03d.json" % clamped
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				return parsed
	return {}


func mark_level_complete(level_num: int) -> void:
	completed_levels[str(level_num)] = true
	if level_num >= unlocked_level and unlocked_level < MAX_LEVELS:
		unlocked_level = level_num + 1
	save_game()


func is_level_completed(level_num: int) -> bool:
	return completed_levels.get(str(level_num), false)


func toggle_sound() -> void:
	sound_enabled = not sound_enabled
	update_drone()
	save_game()
	settings_changed.emit()


func toggle_haptics() -> void:
	haptics_enabled = not haptics_enabled
	save_game()
	settings_changed.emit()


func request_scene(scene_name: String, params: Dictionary = {}) -> void:
	scene_requested.emit(scene_name, params)


func save_game() -> void:
	var data := {
		"current_level": current_level,
		"unlocked_level": unlocked_level,
		"completed_levels": completed_levels,
		"sound_enabled": sound_enabled,
		"haptics_enabled": haptics_enabled,
		"drone_enabled": drone_enabled,
		"ad_free": ad_free,
		"pattern_pack_unlocked": pattern_pack_unlocked,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	current_level = int(parsed.get("current_level", 1))
	unlocked_level = int(parsed.get("unlocked_level", 1))
	completed_levels = parsed.get("completed_levels", {})
	sound_enabled = bool(parsed.get("sound_enabled", true))
	haptics_enabled = bool(parsed.get("haptics_enabled", true))
	drone_enabled = bool(parsed.get("drone_enabled", false))
	ad_free = bool(parsed.get("ad_free", false))
	pattern_pack_unlocked = bool(parsed.get("pattern_pack_unlocked", false))
	update_drone()
