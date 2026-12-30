extends SceneTree

const SaveManagerScript = preload("res://src/save/save_manager.gd")
const SaveStateScript = preload("res://src/save/save_state.gd")
const SaveMigratorScript = preload("res://src/save/save_migrator.gd")
const SaveValidatorScript = preload("res://src/save/save_validator.gd")
const SaveConfigScript = preload("res://src/config/save_config.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")

var _failures: int = 0
var _manager: SaveManager = null

func _initialize() -> void:
	_run_save_migration_tests()

func _run() -> void:
	_run_save_migration_tests()

func _run_save_migration_tests() -> void:
	_manager = SaveManagerScript.new("user://evoworld_save_migration_test")
	_cleanup()
	_test_old_version_migrations()
	_test_newer_save_rejected()
	_cleanup()
	print("SAVE_MIGRATION " + ("ok" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)

func _check(p_condition: bool, p_name: String) -> void:
	if p_condition:
		print("PASS: " + p_name)
	else:
		push_error("FAIL: " + p_name)
		_failures += 1

func _test_old_version_migrations() -> void:
	var core: SimulationCoreScript = SimulationCoreScript.new(4242, 16, 12, 8, 25, "temperate", 180.0)
	core.advance(0.2)
	var state: SaveState = SaveStateScript.new()
	var snapshot: Dictionary = state.capture_state(core)

	var version_one: Dictionary = snapshot.duplicate(true)
	version_one["version"] = 1
	version_one.erase("format")
	version_one.erase("rng_state")
	version_one["world"].erase("rng")
	version_one["creatures"].erase("rng")
	version_one["creatures"]["genetics"].erase("rng")
	version_one["day_cycle"].erase("rng")

	var migrator: SaveMigrator = SaveMigratorScript.new()
	var migrated_one: Dictionary = migrator.migrate_to_current(version_one)
	_check(not migrated_one.is_empty(), "version 1 migrates")
	_check(migrated_one["version"] == SaveConfigScript.CURRENT_VERSION, "version 1 reaches current version")
	var validator: SaveValidator = SaveValidatorScript.new()
	_check(validator.validate(migrated_one), "migrated version 1 is valid")

	var version_zero: Dictionary = snapshot.duplicate(true)
	version_zero.erase("version")
	version_zero.erase("format")
	version_zero.erase("rng_state")
	var migrated_zero: Dictionary = migrator.migrate_to_current(version_zero)
	_check(not migrated_zero.is_empty(), "missing-version save migrates")
	_check(migrated_zero["version"] == SaveConfigScript.CURRENT_VERSION, "missing-version save reaches current version")
	_check(validator.validate(migrated_zero), "migrated missing-version save is valid")

func _test_newer_save_rejected() -> void:
	var path: String = _manager.base_directory + "/newer.json"
	var future: Dictionary = {
		"format": SaveConfigScript.SAVE_FORMAT,
		"version": SaveConfigScript.CURRENT_VERSION + 1,
		"seed": "4242",
		"world": {},
		"creatures": {},
	}
	_check(_manager.save_atomic(path, future) == OK, "future-version fixture writes")
	var result: Dictionary = _manager.load_save_with_status(path)
	_check(not result["ok"], "future-version save is rejected")
	_check(result["status"] == "newer_version", "future-version status is newer_version")
	_check(result["data"].is_empty(), "future-version save exposes no partial state")

func _cleanup() -> void:
	var paths: Array[String] = [
		_manager.autosave_path(),
		_manager.autosave_path() + ".bak",
		_manager.autosave_path() + ".tmp",
		_manager.base_directory + "/newer.json",
		_manager.base_directory + "/newer.json.bak",
		_manager.base_directory + "/newer.json.tmp",
	]
	for slot in range(SaveConfigScript.SLOT_COUNT):
		paths.append(_manager.slot_path(slot))
		paths.append(_manager.slot_path(slot) + ".bak")
		paths.append(_manager.slot_path(slot) + ".tmp")
	for path in paths:
		var absolute_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(absolute_path)
