class_name DailyLoom
extends RefCounted
## Seed-of-day generator and shareable woven-swatch photo renderer.

const SHARE_IMAGE_PATH := "user://daily_swatch.png"


static func get_today_seed() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d["year"]) * 10000 + int(d["month"]) * 100 + int(d["day"])


static func generate_today_level(unlocked_level: int) -> Dictionary:
	var seed_val := get_today_seed()
	# Always slightly harder than current level range
	var grid := clampi(4 + (unlocked_level / 15), 5, 12)
	var colors := clampi(3 + (unlocked_level / 30), 3, 6)
	var tiers := ["must_cross", "locked_pegs", "one_directional", "adjacency", "symmetry"]
	var tier: String = tiers[seed_val % tiers.size()]
	var data := LevelGenerator.generate_from_seed(seed_val, grid, colors, tier)
	data["is_daily"] = true
	return data


static func export_share_swatch(target: Array) -> String:
	var img := PatternBook.render_swatch_image(target, 512, true)
	img.save_png(SHARE_IMAGE_PATH)
	return ProjectSettings.globalize_path(SHARE_IMAGE_PATH)
