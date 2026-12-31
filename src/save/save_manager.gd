class_name SaveManager
extends RefCounted

const SaveConfigScript = preload("res://src/config/save_config.gd")
const SaveStateScript = preload("res://src/save/save_state.gd")
const SaveCodecScript = preload("res://src/save/save_codec.gd")
const SaveMigratorScript = preload("res://src/save/save_migrator.gd")
const SaveValidatorScript = preload("res://src/save/save_validator.gd")

var base_directory: String = SaveConfigScript.SAVE_DIRECTORY
var autosave_interval_seconds: float = SaveConfigScript.DEFAULT_AUTOSAVE_INTERVAL_SECONDS

var _autosave_cooldown: float = 0.0
var _last_error: String = ""
var _last_status: String = "missing"
var _last_source: String = ""

var _state: SaveState = SaveStateScript.new()
var _migrator: SaveMigrator = SaveMigratorScript.new()
var _validator: SaveValidator = SaveValidatorScript.new()

func _init(p_base_directory: String = "") -> void:
	if not p_base_directory.is_empty():
		base_directory = p_base_directory
	ensure_directory()
	_autosave_cooldown = 0.0

func ensure_directory() -> Error:
	_last_error = ""
	var absolute_directory: String = ProjectSettings.globalize_path(base_directory)
	if absolute_directory.is_empty():
		_last_error = "invalid_save_directory"
		return ERR_INVALID_PARAMETER
	return DirAccess.make_dir_recursive_absolute(absolute_directory)

func slot_path(p_slot: int) -> String:
	var slot: int = clampi(p_slot, 0, SaveConfigScript.SLOT_COUNT - 1)
	return base_directory + "/slot_" + str(slot) + ".json"

func autosave_path() -> String:
	return base_directory + "/" + SaveConfigScript.AUTOSAVE_FILENAME

func backup_path(p_path: String) -> String:
	return p_path + ".bak"

func temp_path(p_path: String) -> String:
	return p_path + ".tmp"

func capture_state(p_core: Variant) -> Dictionary:
	var data: Dictionary = _state.capture(p_core)
	_last_error = _state.get_last_error()
	return data

func apply_state(p_core: Variant, p_data: Dictionary) -> bool:
	var ok: bool = _state.restore(p_core, p_data)
	_last_error = _state.get_last_error()
	return ok

func save_core(p_core: Variant, p_slot: int = 1) -> Error:
	return save_slot(p_core, p_slot)

func save(p_core: Variant, p_slot: int = 1) -> Error:
	return save_slot(p_core, p_slot)

func save_slot(p_core: Variant, p_slot: int = 1) -> Error:
	var data: Dictionary = capture_state(p_core)
	if data.is_empty():
		return ERR_CANT_CREATE
	return save_atomic(slot_path(p_slot), data)

func save_manual(p_core: Variant, p_slot: int = 1) -> Error:
	return save_slot(p_core, p_slot)

func save_autosave(p_core: Variant) -> Error:
	var data: Dictionary = capture_state(p_core)
	if data.is_empty():
		return ERR_CANT_CREATE
	var err: Error = save_atomic(autosave_path(), data)
	if err == OK:
		_autosave_cooldown = autosave_interval_seconds
	return err

func save_to_path(p_core: Variant, p_path: String) -> Error:
	var data: Dictionary = capture_state(p_core)
	if data.is_empty():
		return ERR_CANT_CREATE
	return save_atomic(p_path, data)

func save_game(p_core: Variant, p_slot: int = 1) -> Error:
	return save_slot(p_core, p_slot)

func save_atomic(p_path: String, p_data: Dictionary) -> Error:
	var directory_error: Error = ensure_directory()
	if directory_error != OK:
		return directory_error
	var parent_directory: String = p_path.get_base_dir()
	if not parent_directory.is_empty():
		var absolute_parent: String = ProjectSettings.globalize_path(parent_directory)
		if not absolute_parent.is_empty():
			DirAccess.make_dir_recursive_absolute(absolute_parent)

	var tmp_path: String = temp_path(p_path)
	var bak_path: String = backup_path(p_path)

	var absolute_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var absolute_path: String = ProjectSettings.globalize_path(p_path)
	var absolute_bak: String = ProjectSettings.globalize_path(bak_path)
	var previous_status: String = _primary_status(p_path)
	if previous_status == "newer_version":
		_last_error = "save_from_newer_version"
		return ERR_UNAVAILABLE

	var json_text: String = SaveCodecScript.encode_json(p_data)
	if json_text.to_utf8_buffer().size() > SaveConfigScript.MAX_SAVE_BYTES:
		_last_error = "save_too_large"
		return ERR_OUT_OF_MEMORY

	if FileAccess.file_exists(tmp_path):
		var remove_tmp: Error = DirAccess.remove_absolute(absolute_tmp)
		if remove_tmp != OK:
			_last_error = "could_not_remove_old_temp"
			return remove_tmp

	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		_last_error = "could_not_open_temp_save"
		return FileAccess.get_open_error()

	var stored: bool = file.store_string(json_text)
	file.close()
	if not stored:
		_last_error = "could_not_write_temp_save"
		return ERR_FILE_CANT_WRITE
	if not FileAccess.file_exists(tmp_path):
		_last_error = "temp_save_missing_after_write"
		return ERR_FILE_CANT_WRITE

	if previous_status == "ok":
		if FileAccess.file_exists(bak_path):
			var remove_bak: Error = DirAccess.remove_absolute(absolute_bak)
			if remove_bak != OK:
				_last_error = "could_not_remove_old_backup"
				return remove_bak

		var move_backup: Error = DirAccess.rename_absolute(absolute_path, absolute_bak)
		if move_backup != OK:
			if not _copy_file(p_path, bak_path):
				_last_error = "could_not_create_backup"
				return move_backup

	var move_primary: Error = DirAccess.rename_absolute(absolute_tmp, absolute_path)
	if move_primary != OK:
		_last_error = "could_not_install_save"
		if FileAccess.file_exists(bak_path):
			DirAccess.rename_absolute(absolute_bak, absolute_path)
		return move_primary

	_last_error = ""
	return OK

func save_data(p_path: String, p_data: Dictionary) -> Error:
	return save_atomic(p_path, p_data)

func load_save(p_path: String) -> Dictionary:
	var result: Dictionary = load_save_with_status(p_path)
	return result.get("data", {})

func load_save_with_status(p_path: String) -> Dictionary:
	var candidates: Array[String] = [p_path, p_path + ".bak"]
	var saw_file: bool = false
	var newest_error: String = ""

	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		saw_file = true
		var parsed: Dictionary = _parse_json_file(candidate)
		if not parsed["ok"]:
			newest_error = parsed["error"]
			continue

		var data: Dictionary = parsed["data"]
		if not _is_evoworld_save(data):
			_last_status = "ok"
			_last_error = ""
			_last_source = candidate
			return {
				"ok": true,
				"status": "ok",
				"data": data,
				"source": candidate,
				"error": "",
			}

		var detected: int = SaveConfigScript.detected_version(data)
		if detected > SaveConfigScript.CURRENT_VERSION:
			newest_error = "save_from_newer_version"
			break

		var migrated: Dictionary = data
		if detected < SaveConfigScript.CURRENT_VERSION:
			migrated = _migrator.migrate(data, SaveConfigScript.CURRENT_VERSION)
			if migrated.is_empty():
				newest_error = _migrator.get_last_error()
				continue

		if not _validator.validate(migrated):
			newest_error = _validator.get_last_error()
			continue

		_last_status = "ok"
		_last_error = ""
		_last_source = candidate
		return {
			"ok": true,
			"status": "ok",
			"data": migrated,
			"source": candidate,
			"error": "",
		}

	_last_status = "missing" if not saw_file else ("invalid" if newest_error != "save_from_newer_version" else "newer_version")
	_last_error = newest_error if not newest_error.is_empty() else "save_not_found"
	_last_source = ""
	return {
		"ok": false,
		"status": _last_status,
		"data": {},
		"source": "",
		"error": _last_error,
	}

func load_slot(p_slot: int) -> Dictionary:
	return load_save(slot_path(p_slot))

func load_manual(p_slot: int) -> Dictionary:
	return load_slot(p_slot)

func load_autosave() -> Dictionary:
	return load_save(autosave_path())

func load(p_core: Variant, p_slot: int = 1) -> bool:
	return load_slot_into(p_core, p_slot)

func load_game(p_core: Variant, p_slot: int = 1) -> bool:
	return load_slot_into(p_core, p_slot)

func load_slot_into(p_core: Variant, p_slot: int) -> bool:
	var data: Dictionary = load_slot(p_slot)
	if data.is_empty():
		return false
	return apply_state(p_core, data)

func load_save_into(p_core: Variant, p_path: String) -> bool:
	var data: Dictionary = load_save(p_path)
	if data.is_empty():
		return false
	return apply_state(p_core, data)

func create_core_from_save(p_path: String) -> Variant:
	var data: Dictionary = load_save(p_path)
	if data.is_empty():
		return null
	var core: Variant = _state.create_core(data)
	_last_error = _state.get_last_error()
	return core

func create_core(p_data: Dictionary) -> Variant:
	var core: Variant = _state.create_core(p_data)
	_last_error = _state.get_last_error()
	return core

func set_autosave_interval(p_seconds: float) -> void:
	autosave_interval_seconds = maxf(p_seconds, 0.0)

func get_autosave_interval() -> float:
	return autosave_interval_seconds

func reset_autosave_cooldown() -> void:
	_autosave_cooldown = 0.0

func autosave_if_due(p_core: Variant, p_delta_seconds: float) -> bool:
	if p_core == null:
		return false
	_autosave_cooldown -= maxf(p_delta_seconds, 0.0)
	if _autosave_cooldown > 0.0:
		return false
	return save_autosave(p_core) == OK

func tick_autosave(p_core: Variant, p_delta_seconds: float) -> bool:
	return autosave_if_due(p_core, p_delta_seconds)

func slot_exists(p_slot: int) -> bool:
	return FileAccess.file_exists(slot_path(p_slot))

func autosave_exists() -> bool:
	return FileAccess.file_exists(autosave_path())

func delete_slot(p_slot: int) -> Error:
	var path: String = slot_path(p_slot)
	var absolute_path: String = ProjectSettings.globalize_path(path)
	var absolute_bak: String = ProjectSettings.globalize_path(path + ".bak")
	var absolute_tmp: String = ProjectSettings.globalize_path(path + ".tmp")
	var first: Error = OK
	if FileAccess.file_exists(path):
		first = DirAccess.remove_absolute(absolute_path)
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(absolute_bak)
	if FileAccess.file_exists(path + ".tmp"):
		DirAccess.remove_absolute(absolute_tmp)
	return first

func get_last_error() -> String:
	return _last_error

func get_last_status() -> String:
	return _last_status

func get_last_source() -> String:
	return _last_source

func _parse_json_file(p_path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(p_path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "could_not_open_save", "data": {}}
	if file.get_length() > SaveConfigScript.MAX_SAVE_BYTES:
		file.close()
		return {"ok": false, "error": "save_too_large", "data": {}}
	var text: String = file.get_as_text()
	file.close()
	if text.is_empty():
		return {"ok": false, "error": "save_file_is_empty", "data": {}}

	var parser: JSON = JSON.new()
	var error: Error = parser.parse(text)
	if error != OK:
		return {"ok": false, "error": "corrupt_json", "data": {}}

	var parsed: Variant = parser.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "save_root_is_not_dictionary", "data": {}}

	var data: Dictionary = parsed
	if data.is_empty():
		return {"ok": false, "error": "save_data_is_empty", "data": {}}
	var primary: String = p_path.trim_suffix(".bak")
	if not _is_evoworld_save(data) and (primary == autosave_path() or primary.begins_with(base_directory + "/slot_")):
		return {"ok": false, "error": "save_is_not_evoworld_format", "data": {}}
	if data.has("version"):
		data["version"] = SaveConfigScript.detected_version(data)
	elif not _is_evoworld_save(data):
		data["version"] = 0
	if (
		data.get("version") == SaveConfigScript.CURRENT_VERSION
		and _is_evoworld_save(data)
		and not SaveCodecScript.restore_json_precision(data)
	):
		return {"ok": false, "error": "invalid_evolution_precision", "data": {}}
	return {"ok": true, "error": "", "data": data}

func _is_evoworld_save(p_data: Dictionary) -> bool:
	if p_data.has("format") and str(p_data["format"]).begins_with("evoworld"):
		return true
	return p_data.has("world") or p_data.has("creatures") or p_data.has("rng_state")

func _copy_file(p_source: String, p_destination: String) -> bool:
	var content: String = FileAccess.get_file_as_string(p_source)
	if content.is_empty():
		return false
	var destination: FileAccess = FileAccess.open(p_destination, FileAccess.WRITE)
	if destination == null:
		return false
	var ok: bool = destination.store_string(content)
	destination.close()
	return ok

func _primary_status(p_path: String) -> String:
	if not FileAccess.file_exists(p_path):
		return "missing"
	var parsed: Dictionary = _parse_json_file(p_path)
	if not parsed["ok"]:
		return "invalid"
	var data: Dictionary = parsed["data"]
	if not _is_evoworld_save(data):
		return "ok"
	if SaveConfigScript.detected_version(data) > SaveConfigScript.CURRENT_VERSION:
		return "newer_version"
	return "ok" if _validator.validate(data) else "invalid"
