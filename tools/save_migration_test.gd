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
	version_one["world"].erase("base_capacity")
	version_one["world"].erase("previous_land_terrain")
	version_one["world"].erase("rng")
	version_one["creatures"].erase("rng")
	version_one["creatures"].erase("sensor_cache")
	version_one["creatures"]["genetics"].erase("rng")
	version_one["day_cycle"].erase("rng")

	var migrator: SaveMigrator = SaveMigratorScript.new()
	var migrated_one: Dictionary = migrator.migrate_to_current(version_one)
	_check(not migrated_one.is_empty(), "version 1 migrates")
	_check(migrated_one["version"] == SaveConfigScript.CURRENT_VERSION, "version 1 reaches current version")
	_check(
		migrated_one["world"]["base_capacity"] == migrated_one["world"]["capacity"],
		"legacy saves derive base capacity without changing source capacity"
	)
	_check(
		not bool(migrated_one["creatures"]["sensor_cache"]["ready"]),
		"legacy saves rebuild a missing sensor cache deterministically"
	)
	var validator: SaveValidator = SaveValidatorScript.new()
	_check(validator.validate(migrated_one), "migrated version 1 is valid")

	var version_two: Dictionary = snapshot.duplicate(true)
	version_two["version"] = 2
	version_two["world"].erase("base_capacity")
	version_two["world"].erase("previous_land_terrain")
	version_two["creatures"].erase("sensor_cache")
	for raw_creature: Variant in version_two["creatures"]["creatures"]:
		var creature: Dictionary = raw_creature
		creature["genome"].erase("phenotype")
	var migrated_two: Dictionary = migrator.migrate_to_current(version_two)
	_check(not migrated_two.is_empty(), "version 2 migrates")
	_check(
		(migrated_two["creatures"]["creatures"][0]["genome"]["phenotype"] as Dictionary)
			.has_all(["body_size", "hue", "markings", "leg_ratio"]),
		"version 2 migration restores complete phenotype defaults"
	)
	_check(
		(migrated_two["creatures"]["creatures"][0]["behavior"] as Dictionary)
			.has_all(["goal_id", "action_id", "reevaluation_remaining"]),
		"version 2 migration creates a valid behavior state"
	)
	_check(validator.validate(migrated_two), "migrated version 2 is valid")

	var version_three: Dictionary = snapshot.duplicate(true)
	version_three["version"] = 3
	version_three["creatures"].erase("territory")
	for raw_creature: Variant in version_three["creatures"]["creatures"]:
		var creature: Dictionary = raw_creature
		creature.erase("memory")
		var behavior: Dictionary = creature.get("behavior", {}) as Dictionary
		behavior.erase("target_is_memory")
		behavior.erase("target_memory_id")
		behavior.erase("target_source")
	var migrated_three: Dictionary = migrator.migrate_to_current(version_three)
	_check(not migrated_three.is_empty(), "version 3 migrates")
	_check(
		int(migrated_three["version"]) == SaveConfigScript.CURRENT_VERSION
		and migrated_three["creatures"]["creatures"][0]["memory"]["capacity"]
		== 12
		and migrated_three["creatures"]["creatures"][0]["memory"]["records"].is_empty(),
		"version 3 migration creates empty default creature memory"
	)
	_check(
		int(migrated_three["creature_batch_index"]) == 0,
		"version 3 migration supplies the canonical batch index"
	)
	_check(
		migrated_three["creatures"]["territory"]["owners"].is_empty()
		and migrated_three["creatures"]["territory"]["pending"].is_empty(),
		"version 3 migration creates empty default territory without rejection"
	)
	_check(
		migrated_three["creatures"]["creatures"][0]["behavior"]["target_source"]
		in ["none", "direct"]
		and migrated_three["creatures"]["creatures"][0]["behavior"]["target_memory_id"]
		== 0,
		"version 3 migration resets memory target provenance safely"
	)
	_check(validator.validate(migrated_three), "migrated version 3 is valid")

	var version_four: Dictionary = snapshot.duplicate(true)
	version_four["version"] = 4
	for raw_creature: Variant in version_four["creatures"]["creatures"]:
		var creature: Dictionary = raw_creature
		creature.erase("navigation_stuck_seconds")
		creature.erase("navigation_repath_count")
		creature["genome"].erase("swimming_capacity")
	var migrated_four: Dictionary = migrator.migrate_to_current(version_four)
	_check(not migrated_four.is_empty(), "version 4 migrates")
	_check(
		int(migrated_four["version"]) == SaveConfigScript.CURRENT_VERSION
			and float(
				migrated_four["creatures"]["creatures"][0]["genome"][
					"swimming_capacity"
				]
			) == 0.0
			and float(
				migrated_four["creatures"]["creatures"][0][
					"navigation_stuck_seconds"
				]
			) == 0.0,
		"version 4 migration uses conservative land-only swimming defaults"
	)
	_check(
		not bool(
			migrated_four["creatures"]["sensor_cache"]["ready"]
		)
			and (
				migrated_four["creatures"]["sensor_cache"][
					"water_targets"
				] as Array
			).is_empty(),
		"version 4 migration invalidates old center-water sensor targets"
	)
	_check(validator.validate(migrated_four), "migrated version 4 is valid")

	var current_with_legacy_cache: Dictionary = snapshot.duplicate(true)
	current_with_legacy_cache["creatures"]["sensor_cache"]["schema"] = 1
	current_with_legacy_cache["creatures"]["sensor_cache"].erase("revision_lag")
	_check(
		validator.validate(current_with_legacy_cache),
		"current save accepts the previous nested sensor-cache schema"
	)
	var legacy_cache_core: SimulationCoreScript = SimulationCoreScript.new(
		4242,
		16,
		12,
		0,
		25,
		"temperate",
		180.0
	)
	_check(
		state.restore(legacy_cache_core, current_with_legacy_cache),
		"current save with previous cache schema restores"
	)
	_check(
		legacy_cache_core.creatures._sensor_system.is_invalidated(),
		"previous cache schema is conservatively rebuilt on the next step"
	)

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
