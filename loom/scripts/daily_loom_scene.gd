extends Control
## Daily Loom: today's seeded puzzle and shareable woven-swatch photo renderer.

@onready var _preview: TextureRect = $Center/SwatchPreview
@onready var _status_lbl: Label = $Center/StatusLabel
@onready var _btn_weave: Button = $Actions/WeaveButton
@onready var _btn_share: Button = $Actions/ShareButton
@onready var _btn_back: Button = $Header/BackButton

var _daily_data: Dictionary = {}


func _ready() -> void:
	_daily_data = DailyLoom.generate_today_level(GameState.unlocked_level)
	if _daily_data.has("target"):
		var img := PatternBook.render_swatch_image(_daily_data["target"], 256, true)
		_preview.texture = ImageTexture.create_from_image(img)

	_btn_weave.pressed.connect(func():
		GameState.play_sfx("swatch_turn")
		GameState.request_scene("loom", {"custom_data": _daily_data, "transition": true})
	)
	_btn_share.pressed.connect(_on_share_pressed)
	_btn_back.pressed.connect(func():
		GameState.play_sfx("swatch_turn")
		GameState.request_scene("swatch_book", {"transition": true})
	)


func _on_share_pressed() -> void:
	if not _daily_data.has("target"):
		return
	var saved_path := DailyLoom.export_share_swatch(_daily_data["target"])
	GameState.play_sfx("peg_tap")
	_status_lbl.text = "Swatch saved: " + saved_path.get_file()
