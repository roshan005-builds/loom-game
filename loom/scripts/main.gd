extends Control
## Root scene switcher with 12-frame horizontal swatch-page slide transition.

const SCENES := {
	"swatch_book": "res://scenes/swatch_book.tscn",
	"loom": "res://scenes/loom.tscn",
	"pattern_book": "res://scenes/pattern_book.tscn",
	"daily_loom": "res://scenes/daily_loom.tscn",
}

@onready var _container: Control = $SceneContainer
var _current_scene: Control = null
var _sliding: bool = false
var _slide_frames: int = 0
var _slide_old: Control = null
var _slide_new: Control = null


func _ready() -> void:
	GameState.scene_requested.connect(_on_scene_requested)
	if GameState.unlocked_level == 1 and GameState.completed_levels.is_empty():
		_switch_scene("loom", {"level": 1})
	else:
		_switch_scene("swatch_book", {})


func _on_scene_requested(scene_name: String, params: Dictionary) -> void:
	_switch_scene(scene_name, params)


func _switch_scene(scene_name: String, params: Dictionary) -> void:
	var path: String = SCENES.get(scene_name, "")
	if path.is_empty():
		return
	var packed: PackedScene = load(path)
	if packed == null:
		return
	var next_node: Control = packed.instantiate()

	if scene_name == "loom" and next_node.has_method("setup_level"):
		if params.has("custom_data"):
			next_node.setup_level(0, params["custom_data"])
		elif params.has("level"):
			next_node.setup_level(int(params["level"]), GameState.load_level_data(int(params["level"])))

	_container.add_child(next_node)

	if bool(params.get("transition", false)) and _current_scene != null:
		_slide_old = _current_scene
		_slide_new = next_node
		_slide_new.position.x = size.x
		_slide_frames = 0
		_sliding = true
	else:
		if _current_scene != null:
			_current_scene.queue_free()
		_current_scene = next_node


func _process(_delta: float) -> void:
	if not _sliding:
		return
	_slide_frames += 1
	var t := float(_slide_frames) / 12.0
	var w := size.x
	if is_instance_valid(_slide_old):
		_slide_old.position.x = -w * t
	if is_instance_valid(_slide_new):
		_slide_new.position.x = w * (1.0 - t)
	if _slide_frames >= 12:
		_sliding = false
		if is_instance_valid(_slide_old):
			_slide_old.queue_free()
		if is_instance_valid(_slide_new):
			_slide_new.position.x = 0.0
		_current_scene = _slide_new
		_slide_old = null
		_slide_new = null
