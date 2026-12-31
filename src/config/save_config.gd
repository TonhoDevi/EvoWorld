class_name SaveConfig
extends RefCounted

const SAVE_FORMAT: String = "evoworld-save"
const SAVE_FORMAT_VERSION: int = 7
const CURRENT_VERSION: int = SAVE_FORMAT_VERSION
const SAVE_VERSION: int = SAVE_FORMAT_VERSION
const CURRENT_SAVE_VERSION: int = SAVE_FORMAT_VERSION
const SLOT_COUNT: int = 5
const DEFAULT_AUTOSAVE_INTERVAL_SECONDS: float = 60.0
const MAX_SAVE_BYTES: int = 16 * 1024 * 1024
const SAVE_DIRECTORY: String = "user://evoworld_saves"
const AUTOSAVE_FILENAME: String = "autosave.json"

static func detected_version(p_data: Dictionary) -> int:
	var version: Variant = p_data.get("version", p_data.get("format_version", 0))
	if version is int:
		return version
	if version is float and is_finite(version) and version == floorf(version):
		return int(version)
	return -1

static func slot_path(p_slot: int) -> String:
	var slot: int = clampi(p_slot, 0, SLOT_COUNT - 1)
	return SAVE_DIRECTORY + "/slot_" + str(slot) + ".json"

static func autosave_path() -> String:
	return SAVE_DIRECTORY + "/" + AUTOSAVE_FILENAME

static func temp_path(p_path: String) -> String:
	return p_path + ".tmp"

static func backup_path(p_path: String) -> String:
	return p_path + ".bak"

static func ensure_directory(p_directory: String = SAVE_DIRECTORY) -> Error:
	var absolute_directory: String = ProjectSettings.globalize_path(p_directory)
	if absolute_directory.is_empty():
		return ERR_INVALID_PARAMETER
	return DirAccess.make_dir_recursive_absolute(absolute_directory)
