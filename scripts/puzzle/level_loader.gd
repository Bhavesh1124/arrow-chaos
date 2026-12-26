class_name LevelLoader
extends RefCounted
## Loads handcrafted level definitions from res://data/levels.json.

const LEVELS_PATH: String = "res://data/levels.json"


static func load_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not FileAccess.file_exists(LEVELS_PATH):
		return result
	var file := FileAccess.open(LEVELS_PATH, FileAccess.READ)
	if file == null:
		return result
	var text: String = file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_ARRAY:
		for entry in parsed:
			if typeof(entry) == TYPE_DICTIONARY:
				result.append(entry)
	return result
