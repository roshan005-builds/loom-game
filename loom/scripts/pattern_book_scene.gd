extends Control
## Pattern Book: scrollable portfolio of completed 128x128 woven swatches. No score, no rank.

@onready var _grid: GridContainer = $ScrollContainer/SwatchGrid
@onready var _btn_back: Button = $Header/BackButton


func _ready() -> void:
	_btn_back.pressed.connect(func():
		GameState.play_sfx("swatch_turn")
		GameState.request_scene("swatch_book", {"transition": true})
	)
	_populate_portfolio()


func _populate_portfolio() -> void:
	for child in _grid.get_children():
		child.queue_free()

	for lvl in range(1, GameState.MAX_LEVELS + 1):
		if not GameState.is_level_completed(lvl):
			continue
		var tex := PatternBook.load_swatch_texture(lvl)
		if tex == null:
			var data := GameState.load_level_data(lvl)
			if data.has("target"):
				var img := PatternBook.render_swatch_image(data["target"], 128, false)
				tex = ImageTexture.create_from_image(img)
		if tex == null:
			continue
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(128, 128)
		tr.texture = tex
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_grid.add_child(tr)
