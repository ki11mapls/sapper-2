class_name SaveManager
extends RefCounted

static var PATH = "user://progress.json"

static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed if parsed is Dictionary else {}

static func write(data: Dictionary) -> void:
	var file = FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if file == null:
		push_error("Не удалось записать сохранение")
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var error = DirAccess.rename_absolute(PATH + ".tmp", PATH)
	if error != OK:
		push_error("Не удалось заменить сохранение: %s" % error)
