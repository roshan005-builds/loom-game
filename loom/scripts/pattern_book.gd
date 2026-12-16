class_name PatternBook
extends RefCounted
## Saves and loads 128x128 completed pattern swatches for the player's portfolio.

const SWATCH_DIR := "user://pattern_book"


static func save_completed_swatch(level_num: int, target: Array) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SWATCH_DIR))
	var img := render_swatch_image(target, 128, false)
	var path: String = "%s/swatch_%03d.png" % [SWATCH_DIR, level_num]
	img.save_png(path)
	return path


static func load_swatch_texture(level_num: int) -> Texture2D:
	var path: String = "%s/swatch_%03d.png" % [SWATCH_DIR, level_num]
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


static func render_swatch_image(target: Array, size_px: int = 128, photo_style: bool = false) -> Image:
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(GameState.COLOR_LINEN)

	var n := target.size()
	if n <= 0:
		return img

	var margin := 24 if photo_style else 12
	var inner := size_px - margin * 2
	var cell := maxi(2, inner / n)
	var offset := (size_px - cell * n) / 2

	# Subtle table shadow behind swatch if photo_style (for Daily Loom share image)
	if photo_style:
		var shadow_col := Color(0.28, 0.22, 0.18, 0.25)
		for y in range(offset + 4, offset + cell * n + 6):
			for x in range(offset + 4, offset + cell * n + 6):
				if x >= 0 and x < size_px and y >= 0 and y < size_px:
					img.set_pixel(x, y, shadow_col)

	# 2x2 px woven pixel grid
	for r in range(n):
		var row_arr: Array = target[r]
		for c in range(mini(n, row_arr.size())):
			var color_id := int(row_arr[c])
			var base_col := GameState.COLOR_LINEN
			if color_id > 0 and GameState.THREAD_PALETTE.has(color_id):
				base_col = GameState.THREAD_PALETTE[color_id]
			elif color_id == -1:
				base_col = GameState.COLOR_PEG

			var x0 := offset + c * cell
			var y0 := offset + r * cell
			for py in range(y0, y0 + cell):
				for px in range(x0, x0 + cell):
					if px < 0 or px >= size_px or py < 0 or py >= size_px:
						continue
					# Subtle 2x2 weave texture modulation
					var weave := ((px / 2 + py / 2) % 2) == 0
					var col := base_col.darkened(0.06) if weave else base_col
					img.set_pixel(px, py, col)

	return img
