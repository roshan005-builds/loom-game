extends Control
## Tailor's swatch book level select: horizontal scroll of 128x128 fabric swatches.

@onready var _swatch_row: HBoxContainer = $ScrollContainer/SwatchRow
@onready var _btn_daily: Button = $Footer/DailyButton
@onready var _btn_portfolio: Button = $Footer/PatternBookButton


func _ready() -> void:
	_btn_daily.pressed.connect(func():
		GameState.play_sfx("swatch_turn")
		GameState.request_scene("daily_loom", {"transition": true})
	)
	_btn_portfolio.pressed.connect(func():
		GameState.play_sfx("swatch_turn")
		GameState.request_scene("pattern_book", {"transition": true})
	)
	_populate_swatches()


func _populate_swatches() -> void:
	for child in _swatch_row.get_children():
		child.queue_free()

	var swatch_bg: Texture2D = load("res://assets/ui/swatch_bg.png")
	for lvl in range(1, GameState.MAX_LEVELS + 1):
		var card := Button.new()
		card.custom_minimum_size = Vector2(128, 128)
		var locked := lvl > GameState.unlocked_level
		var done := GameState.is_level_completed(lvl)
		card.disabled = locked

		var sb := StyleBoxTexture.new()
		sb.texture = swatch_bg
		card.add_theme_stylebox_override("normal", sb)
		card.add_theme_stylebox_override("hover", sb)
		card.add_theme_stylebox_override("pressed", sb)
		card.add_theme_color_override("font_color", GameState.COLOR_WALNUT)
		card.add_theme_color_override("font_disabled_color", Color(0.55, 0.48, 0.43, 0.6))

		var mark := " ✕" if done else ""
		card.text = "%03d%s" % [lvl, mark]
		var level_idx := lvl
		card.pressed.connect(func():
			GameState.play_sfx("swatch_turn")
			GameState.request_scene("loom", {"level": level_idx, "transition": true})
		)
		_swatch_row.add_child(card)
