class_name ReplayStore
extends RefCounted
## Saves games as PGN + JSON under user://replays and loads JSON replays back.

const DIR: String = "user://replays"


## Writes <name>.pgn and <name>.json. Returns their absolute paths, or an empty array on failure.
static func save(chess: ChessPosition, name: String = "") -> PackedStringArray:
	if DirAccess.make_dir_recursive_absolute(DIR) != OK:
		return PackedStringArray()
	if name == "":
		name = "valtafl-" + Time.get_datetime_string_from_system().replace(":", "").replace("T", "-")
	var base: String = DIR.path_join(name)
	if not _write(base + ".pgn", ChessNotation.to_pgn(chess)) or not _write(base + ".json", ChessNotation.to_json(chess)):
		return PackedStringArray()
	return PackedStringArray([ProjectSettings.globalize_path(base + ".pgn"), ProjectSettings.globalize_path(base + ".json")])


## The game stored in a JSON replay file, or null if unreadable, malformed or illegal.
static func load_json(path: String) -> ChessPosition:
	if not FileAccess.file_exists(path):
		return null
	return ChessNotation.from_json(FileAccess.get_file_as_string(path))


static func _write(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	return true
