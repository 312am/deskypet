extends Node
class_name SaveLoadManager

const SAVE_PATH: String = "user://deskypet_config.json"


func load_config() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}

	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("No se pudo abrir el archivo de configuracion.")
		return {}

	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("La configuracion guardada no es un JSON valido.")
		return {}
	return parsed


func save_config(config: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("No se pudo guardar la configuracion.")
		return
	file.store_string(JSON.stringify(config, "\t"))
