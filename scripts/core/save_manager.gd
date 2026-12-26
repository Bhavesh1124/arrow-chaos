extends Node
## Versioned offline JSON save manager with backup writes and corruption recovery.

const SAVE_PATH: String = "user://arrow_chaos_save.json"
const BACKUP_PATH: String = "user://arrow_chaos_save.bak.json"
const SAVE_VERSION: int = 1

var data: Dictionary = {}


func _ready() -> void:
	load_save()
	ThemeManager.sync_from_save()


func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"unlocked_level": 1,
		"coins": 120,
		"total_escapes": 0,
		"max_bounces": 0,
		"levels": {},
		"settings": {
			"sound": true,
			"haptics": true,
			"theme": "sunlit_cream",
			"colorblind_mode": false,
			"reduced_motion": false,
		},
	}


func load_save() -> void:
	var loaded := _try_read_json(SAVE_PATH)
	if loaded.is_empty():
		loaded = _try_read_json(BACKUP_PATH)
	if loaded.is_empty():
		data = _default_data()
		write_save()
		return
	data = _merge_defaults(loaded, _default_data())
	data["version"] = SAVE_VERSION


func _try_read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func _merge_defaults(target: Dictionary, defaults: Dictionary) -> Dictionary:
	var result: Dictionary = defaults.duplicate(true)
	for key in target.keys():
		if result.has(key) and typeof(result[key]) == TYPE_DICTIONARY and typeof(target[key]) == TYPE_DICTIONARY:
			result[key] = _merge_defaults(target[key], result[key])
		else:
			result[key] = target[key]
	return result


func write_save() -> void:
	var json_text: String = JSON.stringify(data, "\t")
	if FileAccess.file_exists(SAVE_PATH):
		var old_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if old_file != null:
			var prev_text: String = old_file.get_as_text()
			old_file.close()
			var bak := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
			if bak != null:
				bak.store_string(prev_text)
				bak.close()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(json_text)
		file.close()


func get_setting(key: String, default_value = null):
	var settings: Dictionary = data.get("settings", {})
	return settings.get(key, default_value)


func set_setting(key: String, value) -> void:
	if not data.has("settings"):
		data["settings"] = {}
	data["settings"][key] = value
	write_save()


func get_coins() -> int:
	return int(data.get("coins", 0))


func add_coins(amount: int) -> void:
	data["coins"] = max(0, get_coins() + amount)
	write_save()


func spend_coins(amount: int) -> bool:
	if get_coins() < amount:
		return false
	data["coins"] = get_coins() - amount
	write_save()
	return true


func get_unlocked_level() -> int:
	return int(data.get("unlocked_level", 1))


func get_level_record(level_num: int) -> Dictionary:
	var levels: Dictionary = data.get("levels", {})
	return levels.get(str(level_num), {})


func get_level_stars(level_num: int) -> int:
	var rec: Dictionary = get_level_record(level_num)
	return int(rec.get("stars", 0))


func record_level_win(level_num: int, stars: int, moves: int, score: int, max_bounces: int, elapsed: float, total_levels: int) -> void:
	if not data.has("levels"):
		data["levels"] = {}
	var key: String = str(level_num)
	var prev: Dictionary = data["levels"].get(key, {})
	var best_stars: int = max(int(prev.get("stars", 0)), stars)
	var best_score: int = max(int(prev.get("score", 0)), score)
	var prev_moves: int = int(prev.get("moves", 9999))
	var best_moves: int = min(prev_moves, moves)
	data["levels"][key] = {
		"stars": best_stars,
		"score": best_score,
		"moves": best_moves,
		"time": elapsed,
		"completed": true,
	}
	var unlocked: int = get_unlocked_level()
	if level_num >= unlocked and level_num < total_levels:
		data["unlocked_level"] = level_num + 1
	data["max_bounces"] = max(int(data.get("max_bounces", 0)), max_bounces)
	data["total_escapes"] = int(data.get("total_escapes", 0)) + 1
	write_save()


func reset_progress() -> void:
	var old_settings: Dictionary = data.get("settings", {}).duplicate(true)
	data = _default_data()
	data["settings"] = old_settings
	write_save()
