extends Node
## Manages live visual themes (Sunlit Cream & Candy Pop) and color-blind icon cues.

signal theme_changed(theme_id: String)
signal colorblind_changed(enabled: bool)

const THEME_SUNLIT: String = "sunlit_cream"
const THEME_CANDY: String = "candy_pop"

const SHAPE_MAP: Dictionary = {
	"coral": "●",
	"blue": "■",
	"yellow": "▲",
	"green": "◆",
	"purple": "★",
	"orange": "⬟",
	"any": "○",
}

var current_theme_id: String = THEME_SUNLIT
var colorblind_mode: bool = false

var _themes: Dictionary = {
	THEME_SUNLIT: {
		"name": "Sunlit Cream",
		"bg": Color("#F7F5F0"),
		"surface": Color("#FFFFFF"),
		"surface_alt": Color("#EFECE4"),
		"board_bg": Color("#EDE9DF"),
		"cell_bg": Color("#F9F7F2"),
		"cell_border": Color("#E2DDD1"),
		"text": Color("#25283D"),
		"text_muted": Color("#6B7085"),
		"shadow": Color(0.145, 0.157, 0.239, 0.14),
		"accent": Color("#4D96FF"),
		"danger": Color("#FF5E5E"),
		"success": Color("#6BCB77"),
		"bumper": Color("#25283D"),
		"flipper": Color("#FF9F45"),
		"wall": Color("#B8B2A6"),
		"gloss": false,
		"card_radius": 24,
		"arrow_colors": {
			"coral": Color("#FF6B6B"),
			"blue": Color("#4D96FF"),
			"yellow": Color("#FFD93D"),
			"green": Color("#6BCB77"),
			"purple": Color("#9B72CF"),
			"orange": Color("#FF9F45"),
			"any": Color("#9CA3AF"),
		},
	},
	THEME_CANDY: {
		"name": "Candy Pop",
		"bg": Color("#FFF1F7"),
		"surface": Color("#FFFFFF"),
		"surface_alt": Color("#FFE0EE"),
		"board_bg": Color("#FDE2F3"),
		"cell_bg": Color("#FFF9FC"),
		"cell_border": Color("#F7C8E0"),
		"text": Color("#2D1E4F"),
		"text_muted": Color("#7A5C99"),
		"shadow": Color(0.55, 0.20, 0.45, 0.18),
		"accent": Color("#FF4FA3"),
		"danger": Color("#FF3B6B"),
		"success": Color("#00D68F"),
		"bumper": Color("#3C1E70"),
		"flipper": Color("#FFB703"),
		"wall": Color("#D1B3E0"),
		"gloss": true,
		"card_radius": 32,
		"arrow_colors": {
			"coral": Color("#FF4D8D"),
			"blue": Color("#2EC4FF"),
			"yellow": Color("#FFD60A"),
			"green": Color("#00D68F"),
			"purple": Color("#A855F7"),
			"orange": Color("#FF8A3D"),
			"any": Color("#B5A7C6"),
		},
	},
}


func get_theme() -> Dictionary:
	return _themes.get(current_theme_id, _themes[THEME_SUNLIT])


func get_color(key: String) -> Color:
	var t: Dictionary = get_theme()
	return t.get(key, Color.MAGENTA)


func get_arrow_color(color_name: String) -> Color:
	var t: Dictionary = get_theme()
	var map: Dictionary = t["arrow_colors"]
	return map.get(color_name, map["blue"])


func get_shape_glyph(color_name: String) -> String:
	return SHAPE_MAP.get(color_name, "●")


func is_glossy() -> bool:
	return bool(get_theme().get("gloss", false))


func set_theme(theme_id: String) -> void:
	if not _themes.has(theme_id):
		return
	current_theme_id = theme_id
	SaveManager.set_setting("theme", theme_id)
	theme_changed.emit(theme_id)


func toggle_theme() -> void:
	var next_id: String = THEME_CANDY if current_theme_id == THEME_SUNLIT else THEME_SUNLIT
	set_theme(next_id)


func set_colorblind_mode(enabled: bool) -> void:
	colorblind_mode = enabled
	SaveManager.set_setting("colorblind_mode", enabled)
	colorblind_changed.emit(enabled)


func sync_from_save() -> void:
	var saved_theme: String = str(SaveManager.get_setting("theme", THEME_SUNLIT))
	if _themes.has(saved_theme):
		current_theme_id = saved_theme
	colorblind_mode = bool(SaveManager.get_setting("colorblind_mode", false))
